#pragma once

#include "preset.h"

namespace yardfpv {

struct BodyWrench {
	Vec3 force;
	Vec3 torque;
};

// Quad-X mix in Godot body axes. ux/uy/uz request +torque about X/Y/Z.
// Outputs are motor commands in 0..1 after airmode-style desaturation.
void desaturate_motors(float motors[4]);
void mix_motors(const DroneParams &params, float throttle, float ux, float uy, float uz, float motors[4]);
BodyWrench motors_wrench(const DroneParams &params, const float motors[4]);

// Acro flight model. Sticks: +roll right, +pitch nose down, +yaw right, throttle 0..1.
class FlightModel {
public:
	void set_params(const DroneParams &params);
	const DroneParams &params() const { return params_; }

	void reset(const Vec3 &position, const Quat &orientation);
	void set_sticks(float roll, float pitch, float yaw, float throttle);
	void set_world_velocity(const Vec3 &velocity) { velocity_ = velocity; }

	// Fixed-step integration. frame_dt is the outer tick (Godot physics).
	void advance(float frame_dt);
	void apply_impact(const Vec3 &normal, float impact_speed);
	void kill_inward_velocity(const Vec3 &normal);

	const Vec3 &position() const { return position_; }
	const Vec3 &velocity() const { return velocity_; }
	const Quat &orientation() const { return orientation_; }
	const Vec3 &angular_velocity() const { return omega_; }
	void set_position(const Vec3 &position) { position_ = position; }

	float motor(int index) const;
	// roll-right, pitch-nose-up, yaw-right, degrees per second.
	Vec3 pilot_rates_deg() const;
	float full_stick_rate_dps(int axis) const;
	bool upset() const { return upset_timer_ > 0.f; }

private:
	struct Pid {
		PidGains gains;
		float integral = 0.f;
		float prev = 0.f;
		bool primed = false;

		void reset();
		void set_gains(const PidGains &next);
		float step(float error, float dt);
	};

	void substep(float dt);
	float authority() const;
	float rnd();

	DroneParams params_ = default_drone_params();
	Vec3 position_{};
	Vec3 velocity_{};
	Quat orientation_ = Quat::identity();
	Vec3 omega_{};
	float motors_[4] = {0.f, 0.f, 0.f, 0.f};
	float sticks_[4] = {0.f, 0.f, 0.f, 0.f};
	Pid pid_x_{};
	Pid pid_y_{};
	Pid pid_z_{};
	float accum_ = 0.f;
	float upset_timer_ = 0.f;
	float impact_cooldown_ = 0.f;
	uint32_t rng_ = 1;
};

} // namespace yardfpv
