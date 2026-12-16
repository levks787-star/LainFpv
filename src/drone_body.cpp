#include "drone_body.h"

#include <godot_cpp/classes/kinematic_collision3d.hpp>
#include <godot_cpp/classes/rigid_body3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/quaternion.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace godot;

void DroneBody::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_sticks", "roll", "pitch", "yaw", "throttle"), &DroneBody::set_sticks);
	ClassDB::bind_method(D_METHOD("spool_motors"), &DroneBody::spool_motors);
	ClassDB::bind_method(D_METHOD("set_flight_velocity", "velocity"), &DroneBody::set_flight_velocity);
	ClassDB::bind_method(D_METHOD("capture_spawn"), &DroneBody::capture_spawn);
	ClassDB::bind_method(D_METHOD("reset_to_spawn"), &DroneBody::reset_to_spawn);
	ClassDB::bind_method(D_METHOD("place", "position"), &DroneBody::place);
	ClassDB::bind_method(D_METHOD("configure_json", "json"), &DroneBody::configure_json);
	ClassDB::bind_method(D_METHOD("set_rate_curve", "axis", "rc_rate", "super_rate", "expo"), &DroneBody::set_rate_curve);
	ClassDB::bind_static_method("DroneBody", D_METHOD("preview_full_stick_dps", "rc_rate", "super_rate", "expo"), &DroneBody::preview_full_stick_dps);
	ClassDB::bind_method(D_METHOD("get_config_error"), &DroneBody::get_config_error);
	ClassDB::bind_method(D_METHOD("get_speed"), &DroneBody::get_speed);
	ClassDB::bind_method(D_METHOD("get_throttle"), &DroneBody::get_throttle);
	ClassDB::bind_method(D_METHOD("get_altitude"), &DroneBody::get_altitude);
	ClassDB::bind_method(D_METHOD("get_hover_throttle"), &DroneBody::get_hover_throttle);
	ClassDB::bind_method(D_METHOD("get_full_stick_rate_dps", "axis"), &DroneBody::get_full_stick_rate_dps);
	ClassDB::bind_method(D_METHOD("get_pilot_rate_deg"), &DroneBody::get_pilot_rate_deg);
	ClassDB::bind_method(D_METHOD("get_linear_velocity"), &DroneBody::get_linear_velocity);
	ClassDB::bind_method(D_METHOD("get_motor_outputs"), &DroneBody::get_motor_outputs);
	ClassDB::bind_method(D_METHOD("is_upset"), &DroneBody::is_upset);
}

DroneBody::DroneBody() {
	set_motion_mode(MOTION_MODE_FLOATING);
	set_floor_snap_length(0.0);
	flight_.set_params(yardfpv::default_drone_params());
}

void DroneBody::set_sticks(float roll, float pitch, float yaw, float throttle) {
	stick_roll_ = roll;
	stick_pitch_ = pitch;
	stick_yaw_ = yaw;
	stick_throttle_ = throttle;
	flight_.set_sticks(roll, pitch, yaw, throttle);
}

void DroneBody::spool_motors() {
	flight_.set_sticks(stick_roll_, stick_pitch_, stick_yaw_, stick_throttle_);
	flight_.spool_motors();
}

void DroneBody::set_flight_velocity(const Vector3 &velocity) {
	flight_.set_world_velocity(to_vec(velocity));
}

yardfpv::Vec3 DroneBody::to_vec(const Vector3 &v) {
	return {static_cast<float>(v.x), static_cast<float>(v.y), static_cast<float>(v.z)};
}

Vector3 DroneBody::to_godot(const yardfpv::Vec3 &v) {
	return Vector3(v.x, v.y, v.z);
}

void DroneBody::apply_orientation() {
	Transform3D xf = get_global_transform();
	const yardfpv::Quat q = flight_.orientation();
	xf.basis = Basis(Quaternion(q.x, q.y, q.z, q.w));
	set_global_transform(xf);
}

void DroneBody::place(const Vector3 &position) {
	flight_.reset(to_vec(position), yardfpv::Quat::identity());
	Transform3D xf;
	xf.origin = position;
	set_global_transform(xf);
	reset_physics_interpolation();
}

void DroneBody::capture_spawn() {
	spawn_pos_ = get_global_position();
	const Quaternion q = get_global_transform().basis.get_quaternion();
	spawn_quat_ = yardfpv::Quat{static_cast<float>(q.x), static_cast<float>(q.y), static_cast<float>(q.z), static_cast<float>(q.w)};
	has_spawn_ = true;
	flight_.reset(to_vec(spawn_pos_), spawn_quat_);
	reset_physics_interpolation();
}

void DroneBody::reset_to_spawn() {
	if (!has_spawn_) {
		capture_spawn();
		return;
	}
	flight_.reset(to_vec(spawn_pos_), spawn_quat_);
	Transform3D xf;
	xf.origin = spawn_pos_;
	const yardfpv::Quat q = spawn_quat_;
	xf.basis = Basis(Quaternion(q.x, q.y, q.z, q.w));
	set_global_transform(xf);
	reset_physics_interpolation();
}

void DroneBody::set_rate_curve(int axis, float rc_rate, float super_rate, float expo) {
	flight_.set_rate_curve(axis, rc_rate, super_rate, expo);
}

float DroneBody::preview_full_stick_dps(float rc_rate, float super_rate, float expo) {
	yardfpv::RateCurve curve;
	curve.rc_rate = rc_rate;
	curve.super_rate = super_rate;
	curve.expo = expo;
	return yardfpv::betaflight_setpoint_dps(1.f, curve);
}

bool DroneBody::configure_json(const String &json) {
	const CharString utf8 = json.utf8();
	std::string text;
	if (utf8.length() > 0 && utf8.get_data() != nullptr) {
		text.assign(utf8.get_data(), static_cast<size_t>(utf8.length()));
	}
	yardfpv::DroneParams params;
	std::string error;
	if (!yardfpv::load_drone_params_json(text, params, error)) {
		config_error_ = error;
		UtilityFunctions::push_error(String("YardFPV config: ") + String(error.c_str()));
		return false;
	}
	flight_.set_params(params);
	config_error_.clear();
	return true;
}

String DroneBody::get_config_error() const {
	return String(config_error_.c_str());
}

float DroneBody::get_speed() const {
	return flight_.velocity().length();
}

float DroneBody::get_throttle() const {
	return stick_throttle_;
}

float DroneBody::get_altitude() const {
	return static_cast<float>(get_global_position().y);
}

float DroneBody::get_hover_throttle() const {
	return flight_.params().hover_throttle();
}

float DroneBody::get_full_stick_rate_dps(int axis) const {
	return flight_.full_stick_rate_dps(axis);
}

Vector3 DroneBody::get_pilot_rate_deg() const {
	return to_godot(flight_.pilot_rates_deg());
}

Vector3 DroneBody::get_linear_velocity() const {
	return to_godot(flight_.velocity());
}

PackedFloat32Array DroneBody::get_motor_outputs() const {
	PackedFloat32Array out;
	out.resize(4);
	for (int i = 0; i < 4; ++i) {
		out[i] = flight_.motor(i);
	}
	return out;
}

bool DroneBody::is_upset() const {
	return flight_.upset();
}

void DroneBody::_physics_process(double delta) {
	flight_.set_position(to_vec(get_global_position()));
	flight_.set_sticks(stick_roll_, stick_pitch_, stick_yaw_, stick_throttle_);
	const yardfpv::Vec3 pos_before = flight_.position();
	flight_.advance(static_cast<float>(delta));

	apply_orientation();

	const Vector3 motion = to_godot(flight_.position() - pos_before);
	const yardfpv::Vec3 velocity = flight_.velocity();
	const float min_hit = flight_.params().impact_min_speed;

	bool hard = false;
	bool soft = false;
	Vector3 hard_normal;
	Vector3 soft_normal;
	float hard_speed = 0.f;
	bool pushed = false;

	const float distance = static_cast<float>(motion.length());
	int slices = 1;
	if (distance > 0.08f) {
		slices = static_cast<int>(distance / 0.08f) + 1;
		if (slices > 6) {
			slices = 6;
		}
	}
	const Vector3 slice = motion / static_cast<float>(slices);

	for (int s = 0; s < slices && !hard; ++s) {
		Vector3 remain = slice;
		for (int iter = 0; iter < 4; ++iter) {
			if (remain.length() < 1.0e-5) {
				break;
			}
			Ref<KinematicCollision3D> hit = move_and_collide(remain, false, 0.001, false, 1);
			if (hit.is_null()) {
				break;
			}
			if (!pushed) {
				RigidBody3D *rigid = Object::cast_to<RigidBody3D>(hit->get_collider());
				if (rigid != nullptr) {
					pushed = true;
					const float speed = velocity.length();
					if (speed > 0.4f) {
						float mag = speed * flight_.params().mass * 0.45f;
						if (mag > 0.35f) {
							mag = 0.35f;
						}
						rigid->apply_central_impulse(to_godot(velocity) * (mag / speed));
					}
				}
			}
			const Vector3 normal = hit->get_normal();
			const float closing = velocity.dot(to_vec(normal));
			if (closing < -min_hit) {
				hard = true;
				hard_normal = normal;
				hard_speed = -closing;
				break;
			}
			if (closing < 0.f) {
				soft = true;
				soft_normal = normal;
			}
			remain = hit->get_remainder().slide(normal);
		}
	}

	if (hard) {
		flight_.apply_impact(to_vec(hard_normal), hard_speed);
	} else if (soft) {
		flight_.kill_inward_velocity(to_vec(soft_normal));
	}

	flight_.set_position(to_vec(get_global_position()));
	apply_orientation();

	if (get_global_position().y < -5.0) {
		reset_to_spawn();
	}
}
