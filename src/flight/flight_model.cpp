#include "flight_model.h"

#include <cmath>

namespace yardfpv {

namespace {

struct Motor {
	float x;
	float z;
	float spin;
	float mix_x;
	float mix_y;
	float mix_z;
};

// FL, FR, RR, RL. spin +1 is +body-Y prop rotation; reaction torque is opposite.
// mix_* is the motor delta that produces positive torque about that body axis.
void motor_layout(const DroneParams &params, Motor out[4]) {
	const float a = params.arm_m;
	out[0] = {-a, -a, 1.f, 1.f, -1.f, -1.f};
	out[1] = {a, -a, -1.f, 1.f, 1.f, 1.f};
	out[2] = {a, a, 1.f, -1.f, -1.f, 1.f};
	out[3] = {-a, a, -1.f, -1.f, 1.f, -1.f};
}

} // namespace

void desaturate_motors(float motors[4]) {
	float lo = motors[0];
	float hi = motors[0];
	for (int i = 1; i < 4; ++i) {
		if (motors[i] < lo) {
			lo = motors[i];
		}
		if (motors[i] > hi) {
			hi = motors[i];
		}
	}
	const float span = hi - lo;
	if (span > 1.f) {
		const float scale = 1.f / span;
		const float mid = 0.5f * (hi + lo);
		for (int i = 0; i < 4; ++i) {
			motors[i] = (motors[i] - mid) * scale + 0.5f;
		}
		lo = motors[0];
		hi = motors[0];
		for (int i = 1; i < 4; ++i) {
			if (motors[i] < lo) {
				lo = motors[i];
			}
			if (motors[i] > hi) {
				hi = motors[i];
			}
		}
	}
	if (hi > 1.f) {
		const float shift = hi - 1.f;
		for (int i = 0; i < 4; ++i) {
			motors[i] -= shift;
		}
		lo -= shift;
	}
	if (lo < 0.f) {
		const float shift = -lo;
		for (int i = 0; i < 4; ++i) {
			motors[i] += shift;
		}
	}
	for (int i = 0; i < 4; ++i) {
		motors[i] = clampf(motors[i], 0.f, 1.f);
	}
}

void mix_motors(const DroneParams &params, float throttle, float ux, float uy, float uz, float motors[4]) {
	Motor layout[4];
	motor_layout(params, layout);
	for (int i = 0; i < 4; ++i) {
		motors[i] = throttle + ux * layout[i].mix_x + uy * layout[i].mix_y + uz * layout[i].mix_z;
	}
	desaturate_motors(motors);
}

BodyWrench motors_wrench(const DroneParams &params, const float rpm[4]) {
	Motor layout[4];
	motor_layout(params, layout);
	BodyWrench wrench;
	for (int i = 0; i < 4; ++i) {
		const float spun = rpm[i];
		const float thrust = spun * spun * params.max_thrust_per_motor;
		wrench.force.y += thrust;
		// r × F with F = (0, thrust, 0) and r = (x, 0, z).
		wrench.torque.x += -layout[i].z * thrust;
		wrench.torque.z += layout[i].x * thrust;
		wrench.torque.y += -layout[i].spin * params.yaw_torque_per_newton * thrust;
	}
	return wrench;
}

void FlightModel::Pid::reset() {
	integral = 0.f;
	prev = 0.f;
	primed = false;
}

void FlightModel::Pid::set_gains(const PidGains &next) {
	gains = next;
	reset();
}

float FlightModel::Pid::step(float error, float dt) {
	integral += error * dt;
	integral = clampf(integral, -gains.i_limit, gains.i_limit);
	float deriv = 0.f;
	if (primed && gains.kd != 0.f && dt > 0.f) {
		deriv = gains.kd * (error - prev) / dt;
	}
	primed = true;
	prev = error;
	return gains.kp * error + gains.ki * integral + deriv;
}

void FlightModel::set_params(const DroneParams &params) {
	params_ = params;
	if (!(params_.physics_hz >= 100.f)) {
		params_.physics_hz = 1000.f;
	}
	pid_x_.set_gains(params_.pid_pitch);
	pid_y_.set_gains(params_.pid_yaw);
	pid_z_.set_gains(params_.pid_roll);
}

void FlightModel::set_rate_curve(int axis, float rc_rate, float super_rate, float expo) {
	RateCurve *curve = &params_.roll;
	if (axis == 1) {
		curve = &params_.pitch;
	} else if (axis == 2) {
		curve = &params_.yaw;
	}
	curve->rc_rate = rc_rate;
	curve->super_rate = super_rate;
	curve->expo = expo;
}

void FlightModel::reset(const Vec3 &position, const Quat &orientation) {
	position_ = position;
	velocity_ = {};
	orientation_ = orientation.normalized();
	omega_ = {};
	for (int i = 0; i < 4; ++i) {
		motors_[i] = 0.f;
		rpm_[i] = 0.f;
	}
	wash_level_ = 0.f;
	wash_phase_ = 0.f;
	gust_timer_ = 0.f;
	gust_force_ = {};
	gust_torque_ = {};
	gust_target_force_ = {};
	gust_target_torque_ = {};
	accum_ = 0.f;
	upset_timer_ = 0.f;
	impact_cooldown_ = 0.f;
	rng_ = 0xC0FFEEu;
	pid_x_.reset();
	pid_y_.reset();
	pid_z_.reset();
}

void FlightModel::spool_motors() {
	const float cmd = sticks_[3];
	for (int i = 0; i < 4; ++i) {
		rpm_[i] = cmd;
		motors_[i] = cmd;
	}
}

void FlightModel::hold_orientation(const Quat &orientation) {
	orientation_ = orientation.normalized();
	omega_ = {};
}

void FlightModel::set_sticks(float roll, float pitch, float yaw, float throttle) {
	sticks_[0] = clampf(roll, -1.f, 1.f);
	sticks_[1] = clampf(pitch, -1.f, 1.f);
	sticks_[2] = clampf(yaw, -1.f, 1.f);
	sticks_[3] = clampf(throttle, 0.f, 1.f);
}

float FlightModel::motor(int index) const {
	if (index < 0 || index > 3) {
		return 0.f;
	}
	return motors_[index];
}

Vec3 FlightModel::pilot_rates_deg() const {
	// +ωx nose up, +ωy nose left, +ωz right wing up.
	return {
		-rad2deg(omega_.z),
		rad2deg(omega_.x),
		-rad2deg(omega_.y),
	};
}

float FlightModel::full_stick_rate_dps(int axis) const {
	const RateCurve *curve = &params_.roll;
	if (axis == 1) {
		curve = &params_.pitch;
	} else if (axis == 2) {
		curve = &params_.yaw;
	}
	return betaflight_setpoint_dps(1.f, *curve);
}

float FlightModel::authority() const {
	if (upset_timer_ <= 0.f) {
		return 1.f;
	}
	if (upset_timer_ > params_.recover_s) {
		return 0.f;
	}
	if (params_.recover_s <= 1.0e-4f) {
		return 1.f;
	}
	return 1.f - upset_timer_ / params_.recover_s;
}

float FlightModel::rnd() {
	rng_ = rng_ * 1664525u + 1013904223u;
	return static_cast<float>(rng_ >> 8) * (1.f / 16777216.f);
}

float FlightModel::wash_target() const {
	// Own wash only while mostly upright and descending through the column.
	const Vec3 up = rotate(orientation_, Vec3{0.f, 1.f, 0.f});
	if (up.y < 0.82f) {
		return 0.f;
	}
	const Vec3 vb = rotate(orientation_.conjugate(), velocity_);
	const float descent = -vb.y;
	if (descent <= params_.wash_min_descent) {
		return 0.f;
	}
	const float lat_max = params_.wash_lateral_max;
	if (!(lat_max > 1.0e-3f)) {
		return 0.f;
	}
	const float lateral = std::sqrt(vb.x * vb.x + vb.z * vb.z);
	if (lateral >= lat_max) {
		return 0.f;
	}
	const float span = params_.wash_descent_scale > 1.0e-3f ? params_.wash_descent_scale : 1.f;
	const float ds = clampf((descent - params_.wash_min_descent) / span, 0.f, 1.f);
	const float ls = 1.f - lateral / lat_max;
	return ds * ls;
}

float FlightModel::ground_thrust_scale() const {
	const float h0 = params_.ground_effect_height_m;
	if (!(h0 > 0.f) || position_.y < 0.f || position_.y >= h0) {
		return 1.f;
	}
	const Vec3 up = rotate(orientation_, Vec3{0.f, 1.f, 0.f});
	if (up.y < 0.45f) {
		return 1.f;
	}
	const float t = 1.f - position_.y / h0;
	return 1.f + params_.ground_effect_boost * t * t;
}

float FlightModel::turbulence_gain() const {
	const float h0 = params_.ground_boost_height_m;
	if (!(h0 > 0.f) || position_.y < 0.f || position_.y >= h0) {
		return 1.f;
	}
	const float t = 1.f - position_.y / h0;
	return 1.f + (params_.ground_turbulence_gain - 1.f) * t;
}

void FlightModel::update_gust(float dt) {
	gust_timer_ -= dt;
	if (gust_timer_ <= 0.f) {
		const float hold = params_.turbulence_hold_s > 0.05f ? params_.turbulence_hold_s : 0.05f;
		gust_timer_ = hold;
		gust_target_force_ = Vec3{rnd() * 2.f - 1.f, rnd() * 2.f - 1.f, rnd() * 2.f - 1.f};
		gust_target_torque_ = Vec3{rnd() * 2.f - 1.f, rnd() * 2.f - 1.f, rnd() * 2.f - 1.f};
	}
	float tau = params_.turbulence_tau_s;
	if (tau < 1.0e-3f) {
		tau = 1.0e-3f;
	}
	float a = dt / tau;
	if (a > 1.f) {
		a = 1.f;
	}
	gust_force_ = gust_force_ + (gust_target_force_ - gust_force_) * a;
	gust_torque_ = gust_torque_ + (gust_target_torque_ - gust_torque_) * a;
}

void FlightModel::substep(float dt) {
	if (upset_timer_ > 0.f) {
		upset_timer_ -= dt;
		if (upset_timer_ < 0.f) {
			upset_timer_ = 0.f;
		}
	}
	if (impact_cooldown_ > 0.f) {
		impact_cooldown_ -= dt;
		if (impact_cooldown_ < 0.f) {
			impact_cooldown_ = 0.f;
		}
	}

	const float roll_dps = betaflight_setpoint_dps(sticks_[0], params_.roll);
	const float pitch_dps = betaflight_setpoint_dps(sticks_[1], params_.pitch);
	const float yaw_dps = betaflight_setpoint_dps(sticks_[2], params_.yaw);
	// +pitch stick is nose down, +yaw stick is nose right, +roll stick is right wing down.
	const Vec3 target{
		-deg2rad(pitch_dps),
		-deg2rad(yaw_dps),
		-deg2rad(roll_dps),
	};

	const float auth = authority();
	if (auth <= 0.f) {
		pid_x_.reset();
		pid_y_.reset();
		pid_z_.reset();
	}
	const float ux = pid_x_.step(target.x - omega_.x, dt) * auth;
	const float uy = pid_y_.step(target.y - omega_.y, dt) * auth;
	const float uz = pid_z_.step(target.z - omega_.z, dt) * auth;
	float command[4];
	mix_motors(params_, sticks_[3], ux, uy, uz, command);
	for (int i = 0; i < 4; ++i) {
		const float tau = command[i] >= rpm_[i] ? params_.motor_spool_up_s : params_.motor_spool_down_s;
		float follow = dt / (tau > 1.0e-4f ? tau : 1.0e-4f);
		if (follow > 1.f) {
			follow = 1.f;
		}
		rpm_[i] += (command[i] - rpm_[i]) * follow;
		rpm_[i] = clampf(rpm_[i], 0.f, 1.f);
		motors_[i] = rpm_[i];
	}

	const float wash_in = wash_target();
	float wash_follow = dt / 0.12f;
	if (wash_follow > 1.f) {
		wash_follow = 1.f;
	}
	wash_level_ += (wash_in - wash_level_) * wash_follow;
	wash_phase_ += dt * params_.wash_freq_hz;
	if (wash_phase_ > 64.f) {
		wash_phase_ -= 64.f;
	}

	float thrust_scale = ground_thrust_scale() * (1.f - params_.wash_thrust_loss * wash_level_);
	if (thrust_scale < 0.f) {
		thrust_scale = 0.f;
	}
	const float thrust_root = std::sqrt(thrust_scale);
	float spun[4];
	for (int i = 0; i < 4; ++i) {
		spun[i] = rpm_[i] * thrust_root;
	}
	const BodyWrench wrench = motors_wrench(params_, spun);

	const Vec3 vb = rotate(orientation_.conjugate(), velocity_);
	const Vec3 drag_body{
		-(params_.drag_side * std::fabs(vb.x) + params_.linear_drag) * vb.x,
		-(params_.drag_vertical * std::fabs(vb.y) + params_.linear_drag) * vb.y,
		-(params_.drag_forward * std::fabs(vb.z) + params_.linear_drag) * vb.z,
	};
	update_gust(dt);
	const float gust = turbulence_gain();
	const Vec3 force_world = rotate(orientation_, wrench.force + drag_body) +
			gust_force_ * (params_.turbulence_accel * params_.mass * gust);
	Vec3 accel = force_world / params_.mass;
	accel.y -= kGravity;
	velocity_ = velocity_ + accel * dt;

	const float speed = velocity_.length();
	if (speed > 80.f) {
		velocity_ = velocity_ * (80.f / speed);
	}

	Vec3 torque = wrench.torque - omega_ * params_.angular_drag;
	Motor layout[4];
	motor_layout(params_, layout);
	float ang_mom = 0.f;
	for (int i = 0; i < 4; ++i) {
		ang_mom += layout[i].spin * params_.prop_gyro * rpm_[i];
	}
	torque = torque - omega_.cross(Vec3{0.f, ang_mom, 0.f});
	const float wave = wash_phase_ * (2.f * kPi);
	torque.x += params_.wash_torque * wash_level_ * std::sin(wave);
	torque.z += params_.wash_torque * wash_level_ * std::cos(wave);
	torque.x += gust_torque_.x * params_.turbulence_rate * params_.inertia_x * gust;
	torque.y += gust_torque_.y * params_.turbulence_rate * params_.inertia_y * gust;
	torque.z += gust_torque_.z * params_.turbulence_rate * params_.inertia_z * gust;
	const Vec3 inertia_omega{
		params_.inertia_x * omega_.x,
		params_.inertia_y * omega_.y,
		params_.inertia_z * omega_.z,
	};
	torque = torque - omega_.cross(inertia_omega);
	omega_.x += torque.x / params_.inertia_x * dt;
	omega_.y += torque.y / params_.inertia_y * dt;
	omega_.z += torque.z / params_.inertia_z * dt;
	omega_.x = clampf(omega_.x, -40.f, 40.f);
	omega_.y = clampf(omega_.y, -40.f, 40.f);
	omega_.z = clampf(omega_.z, -40.f, 40.f);

	orientation_ = (orientation_ * Quat::from_rotvec(omega_ * dt)).normalized();
	position_ = position_ + velocity_ * dt;

	if (!position_.is_finite() || !velocity_.is_finite() || !omega_.is_finite() || !orientation_.is_finite()) {
		velocity_ = {};
		omega_ = {};
		orientation_ = Quat::identity();
		if (!position_.is_finite()) {
			position_ = {};
		}
	}
}

void FlightModel::advance(float frame_dt) {
	if (!(frame_dt > 0.f)) {
		return;
	}
	if (frame_dt > 0.05f) {
		frame_dt = 0.05f;
	}
	accum_ += frame_dt;
	const float dt = 1.f / params_.physics_hz;
	int steps = 0;
	constexpr int kMaxSteps = 32;
	while (accum_ >= dt && steps < kMaxSteps) {
		substep(dt);
		accum_ -= dt;
		++steps;
	}
	if (steps == kMaxSteps) {
		accum_ = 0.f;
	}
}

void FlightModel::apply_impact(const Vec3 &normal, float impact_speed) {
	if (impact_cooldown_ > 0.f || !(impact_speed >= params_.impact_min_speed)) {
		return;
	}
	const float nlen = normal.length();
	if (nlen < 1.0e-6f) {
		return;
	}
	const Vec3 n = normal / nlen;
	const float vn = velocity_.dot(n);
	if (vn < 0.f) {
		velocity_ = velocity_ - (1.f + params_.restitution) * vn * n;
	}

	float mag = impact_speed * params_.impact_spin_per_mps;
	if (mag > params_.impact_max_spin) {
		mag = params_.impact_max_spin;
	}
	Vec3 axis{rnd() * 2.f - 1.f, rnd() * 2.f - 1.f, rnd() * 2.f - 1.f};
	const float alen = axis.length();
	if (alen < 1.0e-4f) {
		axis = {0.f, 1.f, 0.f};
	} else {
		axis = axis / alen;
	}
	omega_ = omega_ + axis * mag;
	upset_timer_ = params_.tumble_s + params_.recover_s;
	impact_cooldown_ = params_.impact_cooldown_s;
	pid_x_.reset();
	pid_y_.reset();
	pid_z_.reset();
}

void FlightModel::kill_inward_velocity(const Vec3 &normal) {
	const float nlen = normal.length();
	if (nlen < 1.0e-6f) {
		return;
	}
	const Vec3 n = normal / nlen;
	const float vn = velocity_.dot(n);
	if (vn < 0.f) {
		velocity_ = velocity_ - vn * n;
	}
}

} // namespace yardfpv
