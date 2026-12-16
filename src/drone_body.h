#pragma once

#include "flight_model.h"

#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <string>

namespace godot {

// Thin Godot body around yardfpv::FlightModel. The model integrates in global
// Godot space (+X right, +Y up, nose -Z). Parent should stay unrotated.
class DroneBody : public CharacterBody3D {
	GDCLASS(DroneBody, CharacterBody3D)

public:
	DroneBody();
	void _physics_process(double delta) override;

	void set_sticks(float roll, float pitch, float yaw, float throttle);
	void spool_motors();
	void set_flight_velocity(const Vector3 &velocity);
	void capture_spawn();
	void reset_to_spawn();
	void place(const Vector3 &position);
	bool configure_json(const String &json);
	void set_rate_curve(int axis, float rc_rate, float super_rate, float expo);
	static float preview_full_stick_dps(float rc_rate, float super_rate, float expo);
	String get_config_error() const;

	float get_speed() const;
	float get_throttle() const;
	float get_altitude() const;
	float get_hover_throttle() const;
	float get_full_stick_rate_dps(int axis) const;
	Vector3 get_pilot_rate_deg() const;
	Vector3 get_linear_velocity() const;
	PackedFloat32Array get_motor_outputs() const;
	bool is_upset() const;

protected:
	static void _bind_methods();

private:
	void apply_orientation();
	static yardfpv::Vec3 to_vec(const Vector3 &v);
	static Vector3 to_godot(const yardfpv::Vec3 &v);

	yardfpv::FlightModel flight_;
	float stick_roll_ = 0.f;
	float stick_pitch_ = 0.f;
	float stick_yaw_ = 0.f;
	float stick_throttle_ = 0.f;
	Vector3 spawn_pos_;
	yardfpv::Quat spawn_quat_ = yardfpv::Quat::identity();
	bool has_spawn_ = false;
	std::string config_error_;
};

} // namespace godot
