#include "preset.h"

#include <cctype>
#include <cstdlib>
#include <utility>
#include <vector>

namespace yardfpv {

namespace {

struct Json {
	enum Type { NUL, BOOL, NUM, STR, ARR, OBJ };
	Type type = NUL;
	bool b = false;
	double num = 0.0;
	std::string str;
	std::vector<Json> arr;
	std::vector<std::pair<std::string, Json>> obj;

	const Json *get(const std::string &key) const {
		if (type != OBJ) {
			return nullptr;
		}
		for (const auto &kv : obj) {
			if (kv.first == key) {
				return &kv.second;
			}
		}
		return nullptr;
	}
};

class Parser {
public:
	explicit Parser(const std::string &text) : s_(text) {}

	bool parse(Json &out, std::string &error) {
		skip();
		if (!parse_value(out, error)) {
			return false;
		}
		skip();
		if (i_ != s_.size()) {
			error = "trailing data in json";
			return false;
		}
		return true;
	}

private:
	const std::string &s_;
	size_t i_ = 0;

	void skip() {
		while (i_ < s_.size() && std::isspace(static_cast<unsigned char>(s_[i_]))) {
			++i_;
		}
	}

	bool fail(const char *msg, std::string &error) {
		error = msg;
		return false;
	}

	bool parse_value(Json &out, std::string &error) {
		skip();
		if (i_ >= s_.size()) {
			return fail("unexpected end of json", error);
		}
		const char c = s_[i_];
		if (c == '{') {
			return parse_object(out, error);
		}
		if (c == '[') {
			return parse_array(out, error);
		}
		if (c == '"') {
			out.type = Json::STR;
			return parse_string(out.str, error);
		}
		if (c == 't' || c == 'f') {
			return parse_bool(out, error);
		}
		if (c == 'n') {
			return parse_null(out, error);
		}
		if (c == '-' || (c >= '0' && c <= '9')) {
			return parse_number(out, error);
		}
		return fail("invalid json value", error);
	}

	bool parse_object(Json &out, std::string &error) {
		++i_;
		out.type = Json::OBJ;
		skip();
		if (i_ < s_.size() && s_[i_] == '}') {
			++i_;
			return true;
		}
		while (i_ < s_.size()) {
			skip();
			std::string key;
			if (!parse_string(key, error)) {
				return false;
			}
			skip();
			if (i_ >= s_.size() || s_[i_] != ':') {
				return fail("expected ':'", error);
			}
			++i_;
			Json value;
			if (!parse_value(value, error)) {
				return false;
			}
			out.obj.emplace_back(std::move(key), std::move(value));
			skip();
			if (i_ < s_.size() && s_[i_] == ',') {
				++i_;
				continue;
			}
			if (i_ < s_.size() && s_[i_] == '}') {
				++i_;
				return true;
			}
			return fail("expected ',' or '}'", error);
		}
		return fail("unterminated object", error);
	}

	bool parse_array(Json &out, std::string &error) {
		++i_;
		out.type = Json::ARR;
		skip();
		if (i_ < s_.size() && s_[i_] == ']') {
			++i_;
			return true;
		}
		while (i_ < s_.size()) {
			Json value;
			if (!parse_value(value, error)) {
				return false;
			}
			out.arr.push_back(std::move(value));
			skip();
			if (i_ < s_.size() && s_[i_] == ',') {
				++i_;
				continue;
			}
			if (i_ < s_.size() && s_[i_] == ']') {
				++i_;
				return true;
			}
			return fail("expected ',' or ']'", error);
		}
		return fail("unterminated array", error);
	}

	bool parse_string(std::string &out, std::string &error) {
		if (i_ >= s_.size() || s_[i_] != '"') {
			return fail("expected string", error);
		}
		++i_;
		out.clear();
		while (i_ < s_.size()) {
			char c = s_[i_++];
			if (c == '"') {
				return true;
			}
			if (c == '\\') {
				if (i_ >= s_.size()) {
					return fail("bad string escape", error);
				}
				char e = s_[i_++];
				if (e == '"' || e == '\\' || e == '/') {
					out.push_back(e);
				} else if (e == 'n') {
					out.push_back('\n');
				} else if (e == 't') {
					out.push_back('\t');
				} else if (e == 'r') {
					out.push_back('\r');
				} else {
					return fail("unsupported string escape", error);
				}
			} else {
				out.push_back(c);
			}
		}
		return fail("unterminated string", error);
	}

	bool parse_number(Json &out, std::string &error) {
		const char *begin = s_.c_str() + i_;
		char *end = nullptr;
		out.num = std::strtod(begin, &end);
		if (end == begin) {
			return fail("bad number", error);
		}
		i_ += static_cast<size_t>(end - begin);
		out.type = Json::NUM;
		return true;
	}

	bool consume(const char *lit) {
		const size_t n = std::char_traits<char>::length(lit);
		if (s_.compare(i_, n, lit) != 0) {
			return false;
		}
		i_ += n;
		return true;
	}

	bool parse_bool(Json &out, std::string &error) {
		out.type = Json::BOOL;
		if (consume("true")) {
			out.b = true;
			return true;
		}
		if (consume("false")) {
			out.b = false;
			return true;
		}
		return fail("invalid bool", error);
	}

	bool parse_null(Json &out, std::string &error) {
		if (!consume("null")) {
			return fail("invalid null", error);
		}
		out.type = Json::NUL;
		return true;
	}
};

bool need_num(const Json &obj, const char *key, float &dst, std::string &error) {
	const Json *v = obj.get(key);
	if (!v || v->type != Json::NUM || !is_finite_f(static_cast<float>(v->num))) {
		error = std::string("missing number ") + key;
		return false;
	}
	dst = static_cast<float>(v->num);
	return true;
}

bool need_obj(const Json &obj, const char *key, const Json *&dst, std::string &error) {
	dst = obj.get(key);
	if (!dst || dst->type != Json::OBJ) {
		error = std::string("missing object ") + key;
		return false;
	}
	return true;
}

bool read_rate(const Json &obj, RateCurve &dst, std::string &error) {
	if (!need_num(obj, "rc_rate", dst.rc_rate, error)) {
		return false;
	}
	if (!need_num(obj, "super_rate", dst.super_rate, error)) {
		return false;
	}
	if (!need_num(obj, "expo", dst.expo, error)) {
		return false;
	}
	if (const Json *lim = obj.get("limit_dps")) {
		if (lim->type != Json::NUM) {
			error = "limit_dps must be a number";
			return false;
		}
		dst.limit_dps = static_cast<float>(lim->num);
	} else {
		dst.limit_dps = 1998.f;
	}
	return true;
}

bool read_pid(const Json &obj, PidGains &dst, std::string &error) {
	if (!need_num(obj, "kp", dst.kp, error)) {
		return false;
	}
	if (!need_num(obj, "ki", dst.ki, error)) {
		return false;
	}
	if (!need_num(obj, "kd", dst.kd, error)) {
		return false;
	}
	if (!need_num(obj, "i_limit", dst.i_limit, error)) {
		return false;
	}
	return true;
}

bool read_opt_num(const Json &obj, const char *key, float &dst, std::string &error) {
	const Json *v = obj.get(key);
	if (!v) {
		return true;
	}
	if (v->type != Json::NUM || !is_finite_f(static_cast<float>(v->num))) {
		error = std::string("bad number ") + key;
		return false;
	}
	dst = static_cast<float>(v->num);
	return true;
}

} // namespace

DroneParams default_drone_params() {
	DroneParams p;
	p.name = "5inch_freestyle";
	p.mass = 0.58f;
	p.inertia_x = 0.0016f;
	p.inertia_y = 0.0024f;
	p.inertia_z = 0.0014f;
	p.arm_m = 0.078f;
	p.max_thrust_per_motor = 9.25f;
	p.yaw_torque_per_newton = 0.015f;
	p.linear_drag = 0.06f;
	p.drag_forward = 0.012f;
	p.drag_side = 0.020f;
	p.drag_vertical = 0.018f;
	p.angular_drag = 0.004f;
	p.motor_spool_up_s = 0.065f;
	p.motor_spool_down_s = 0.095f;
	p.prop_gyro = 0.0035f;
	p.wash_min_descent = 3.0f;
	p.wash_descent_scale = 10.f;
	p.wash_lateral_max = 7.0f;
	p.wash_thrust_loss = 0.34f;
	p.wash_torque = 0.064f;
	p.wash_freq_hz = 8.0f;
	p.turbulence_accel = 0.12f;
	p.turbulence_rate = 0.35f;
	p.turbulence_tau_s = 0.28f;
	p.turbulence_hold_s = 0.40f;
	p.ground_boost_height_m = 1.0f;
	p.ground_turbulence_gain = 2.5f;
	p.ground_effect_height_m = 0.60f;
	p.ground_effect_boost = 0.15f;
	p.restitution = 0.4f;
	p.physics_hz = 1000.f;
	p.impact_min_speed = 2.f;
	p.impact_spin_per_mps = 0.9f;
	p.impact_max_spin = 16.f;
	p.tumble_s = 0.35f;
	p.recover_s = 0.25f;
	p.impact_cooldown_s = 0.2f;

	p.roll = RateCurve{1.f, 0.73f, 0.10f, 1998.f};
	p.pitch = RateCurve{1.f, 0.73f, 0.10f, 1998.f};
	p.yaw = RateCurve{1.f, 0.70f, 0.f, 1998.f};

	p.pid_roll = PidGains{0.05f, 0.40f, 0.f, 0.30f};
	p.pid_pitch = PidGains{0.05f, 0.40f, 0.f, 0.30f};
	p.pid_yaw = PidGains{0.45f, 2.50f, 0.f, 0.45f};
	return p;
}

bool load_drone_params_json(const std::string &json, DroneParams &out, std::string &error) {
	Parser parser(json);
	Json root;
	if (!parser.parse(root, error)) {
		return false;
	}
	if (root.type != Json::OBJ) {
		error = "preset root must be an object";
		return false;
	}

	DroneParams p = default_drone_params();
	if (const Json *name = root.get("name")) {
		if (name->type == Json::STR) {
			p.name = name->str;
		}
	}
	if (!need_num(root, "mass_kg", p.mass, error)) {
		return false;
	}
	const Json *inertia = root.get("inertia_kgm2");
	if (!inertia || inertia->type != Json::ARR || inertia->arr.size() != 3) {
		error = "inertia_kgm2 must be [Ix, Iy, Iz]";
		return false;
	}
	for (int i = 0; i < 3; ++i) {
		if (inertia->arr[static_cast<size_t>(i)].type != Json::NUM) {
			error = "inertia_kgm2 entries must be numbers";
			return false;
		}
	}
	p.inertia_x = static_cast<float>(inertia->arr[0].num);
	p.inertia_y = static_cast<float>(inertia->arr[1].num);
	p.inertia_z = static_cast<float>(inertia->arr[2].num);

	if (!need_num(root, "arm_m", p.arm_m, error)) {
		return false;
	}
	if (!need_num(root, "max_thrust_per_motor_n", p.max_thrust_per_motor, error)) {
		return false;
	}
	if (!need_num(root, "yaw_torque_per_newton", p.yaw_torque_per_newton, error)) {
		return false;
	}
	if (!need_num(root, "linear_drag", p.linear_drag, error)) {
		return false;
	}
	if (!read_opt_num(root, "drag_forward", p.drag_forward, error)) {
		return false;
	}
	if (!read_opt_num(root, "drag_side", p.drag_side, error)) {
		return false;
	}
	if (!read_opt_num(root, "drag_vertical", p.drag_vertical, error)) {
		return false;
	}
	if (!read_opt_num(root, "motor_spool_up_s", p.motor_spool_up_s, error)) {
		return false;
	}
	if (!read_opt_num(root, "motor_spool_down_s", p.motor_spool_down_s, error)) {
		return false;
	}
	if (!read_opt_num(root, "prop_gyro", p.prop_gyro, error)) {
		return false;
	}
	if (!read_opt_num(root, "wash_min_descent", p.wash_min_descent, error)) {
		return false;
	}
	if (!read_opt_num(root, "wash_descent_scale", p.wash_descent_scale, error)) {
		return false;
	}
	if (!read_opt_num(root, "wash_lateral_max", p.wash_lateral_max, error)) {
		return false;
	}
	if (!read_opt_num(root, "wash_thrust_loss", p.wash_thrust_loss, error)) {
		return false;
	}
	if (!read_opt_num(root, "wash_torque", p.wash_torque, error)) {
		return false;
	}
	if (!read_opt_num(root, "wash_freq_hz", p.wash_freq_hz, error)) {
		return false;
	}
	if (!read_opt_num(root, "turbulence_accel", p.turbulence_accel, error)) {
		return false;
	}
	if (!read_opt_num(root, "turbulence_rate", p.turbulence_rate, error)) {
		return false;
	}
	if (!read_opt_num(root, "turbulence_tau_s", p.turbulence_tau_s, error)) {
		return false;
	}
	if (!read_opt_num(root, "turbulence_hold_s", p.turbulence_hold_s, error)) {
		return false;
	}
	if (!read_opt_num(root, "ground_boost_height_m", p.ground_boost_height_m, error)) {
		return false;
	}
	if (!read_opt_num(root, "ground_turbulence_gain", p.ground_turbulence_gain, error)) {
		return false;
	}
	if (!read_opt_num(root, "ground_effect_height_m", p.ground_effect_height_m, error)) {
		return false;
	}
	if (!read_opt_num(root, "ground_effect_boost", p.ground_effect_boost, error)) {
		return false;
	}
	if (!need_num(root, "angular_drag", p.angular_drag, error)) {
		return false;
	}
	if (!need_num(root, "restitution", p.restitution, error)) {
		return false;
	}
	if (!need_num(root, "physics_hz", p.physics_hz, error)) {
		return false;
	}

	const Json *impact = nullptr;
	if (!need_obj(root, "impact", impact, error)) {
		return false;
	}
	if (!need_num(*impact, "min_speed_mps", p.impact_min_speed, error)) {
		return false;
	}
	if (!need_num(*impact, "spin_per_mps", p.impact_spin_per_mps, error)) {
		return false;
	}
	if (!need_num(*impact, "max_spin_rad_s", p.impact_max_spin, error)) {
		return false;
	}
	if (!need_num(*impact, "tumble_s", p.tumble_s, error)) {
		return false;
	}
	if (!need_num(*impact, "recover_s", p.recover_s, error)) {
		return false;
	}
	if (!need_num(*impact, "cooldown_s", p.impact_cooldown_s, error)) {
		return false;
	}

	const Json *rates = nullptr;
	if (!need_obj(root, "rates", rates, error)) {
		return false;
	}
	const Json *roll = nullptr;
	const Json *pitch = nullptr;
	const Json *yaw = nullptr;
	if (!need_obj(*rates, "roll", roll, error) || !read_rate(*roll, p.roll, error)) {
		return false;
	}
	if (!need_obj(*rates, "pitch", pitch, error) || !read_rate(*pitch, p.pitch, error)) {
		return false;
	}
	if (!need_obj(*rates, "yaw", yaw, error) || !read_rate(*yaw, p.yaw, error)) {
		return false;
	}

	const Json *pid = nullptr;
	if (!need_obj(root, "pid", pid, error)) {
		return false;
	}
	const Json *pid_roll = nullptr;
	const Json *pid_pitch = nullptr;
	const Json *pid_yaw = nullptr;
	if (!need_obj(*pid, "roll", pid_roll, error) || !read_pid(*pid_roll, p.pid_roll, error)) {
		return false;
	}
	if (!need_obj(*pid, "pitch", pid_pitch, error) || !read_pid(*pid_pitch, p.pid_pitch, error)) {
		return false;
	}
	if (!need_obj(*pid, "yaw", pid_yaw, error) || !read_pid(*pid_yaw, p.pid_yaw, error)) {
		return false;
	}

	if (!(p.mass > 0.f) || !(p.inertia_x > 0.f) || !(p.inertia_y > 0.f) || !(p.inertia_z > 0.f)) {
		error = "mass and inertia must be positive";
		return false;
	}
	if (!(p.max_thrust_per_motor > 0.f) || !(p.arm_m > 0.f)) {
		error = "thrust and arm must be positive";
		return false;
	}
	if (!(p.physics_hz >= 100.f && p.physics_hz <= 4000.f)) {
		error = "physics_hz must be between 100 and 4000";
		return false;
	}
	if (!(p.restitution >= 0.f && p.restitution <= 1.f)) {
		error = "restitution must be between 0 and 1";
		return false;
	}
	if (!(p.motor_spool_up_s > 0.f) || !(p.motor_spool_down_s > 0.f)) {
		error = "motor spool time must be positive";
		return false;
	}
	if (p.drag_forward < 0.f || p.drag_side < 0.f || p.drag_vertical < 0.f || p.linear_drag < 0.f) {
		error = "drag must be non-negative";
		return false;
	}
	if (p.wash_thrust_loss < 0.f || p.wash_thrust_loss > 0.85f) {
		error = "wash_thrust_loss must be between 0 and 0.85";
		return false;
	}

	out = p;
	error.clear();
	return true;
}

} // namespace yardfpv
