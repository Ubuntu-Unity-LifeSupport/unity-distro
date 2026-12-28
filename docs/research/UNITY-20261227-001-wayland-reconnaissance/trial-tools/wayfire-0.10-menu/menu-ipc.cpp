#include "wfprop.hpp"
#include <wayfire/plugin.hpp>
#include <wayfire/core.hpp>
#include <wayfire/plugins/common/shared-core-data.hpp>
#include <wayfire/plugins/ipc/ipc-helpers.hpp>
#include <wayfire/plugins/ipc/ipc-method-repository.hpp>
class menu_ipc : public wf::plugin_interface_t
{
    wf::shared_data::ref_ptr_t<wf::ipc::method_repository_t> repo;
    wf::ipc::method_callback list = [=] (auto) { 
        wf::json_t r = wf::json_t::array();
        for (auto& v : wf::get_core().get_all_views())
        {
            wf::json_t o; o["id"] = (int64_t)v->get_id(); o["title"] = v->get_title(); o["app-id"] = v->get_app_id();
            for (auto k : {"kde-appmenu-service-name", "kde-appmenu-object-path", "gtk-shell-app-menu-path", "gtk-shell-menubar-path",
                "gtk-shell-unique-bus-name", "gtk-shell-window-object-path", "gtk-shell-application-object-path"})
                if (auto p = v->get_data<menu_prop_t>(k)) o[k] = p->value;
            r.append(o);
        }
        return r; };
  public:
    void init() override { repo->register_method("unity/menus", list); }
    void fini() override { repo->unregister_method("unity/menus"); }
};
DECLARE_WAYFIRE_PLUGIN(menu_ipc);
