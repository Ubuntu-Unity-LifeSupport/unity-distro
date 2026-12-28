#pragma once
#include <string>
#include <memory>
#include <wayfire/object.hpp>
#include <wayfire/view.hpp>
struct menu_prop_t : public wf::custom_data_t { std::string value; };
static inline void wf_set_prop(wayfire_view v, const std::string& n, const char *s)
{ auto p = std::make_unique<menu_prop_t>(); p->value = s; v->store_data<menu_prop_t>(std::move(p), n); }
