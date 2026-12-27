#include <node_api.h>

#include <format>
#include <string>

// std::format needs a newer libstdc++ than Debian's.
static napi_value Init(napi_env env, napi_value) {
  const std::string text = std::format("{:.3f}", 1.4142);
  napi_value value;
  napi_create_string_utf8(env, text.c_str(), text.size(), &value);
  return value;
}

NAPI_MODULE(NODE_GYP_MODULE_NAME, Init)
