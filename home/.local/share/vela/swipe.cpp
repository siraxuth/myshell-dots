// Render the two workspaces chosen by Lua without changing focus while dragging.
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/state/WorkspaceState.hpp>
#include <hyprland/src/workspace/HLWorkspace.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <lua.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>

namespace {
struct Participant {
    PHLWORKSPACEREF ref;
    Vector2D offset;
    float alpha = 1;
    bool forced = false;

    void show(const PHLWORKSPACE& ws, double x) {
        if (ref.lock() != ws) {
            restore();
            ref = ws;
            offset = ws->m_renderOffset->goal();
            alpha = ws->m_alpha->goal();
            forced = ws->m_forceRendering;
        }
        ws->m_forceRendering = true;
        ws->m_renderOffset->setValueAndWarp(Vector2D(x, 0.0));
        ws->m_alpha->setValueAndWarp(1.F);
        ws->updateWindowDecos();
    }
    void restore() {
        if (const auto ws = ref.lock()) {
            ws->m_forceRendering = forced;
            if (const auto mon = ws->m_monitor.lock(); mon && mon->m_enabled) {
                if (!ws->m_renderOffset->isBeingAnimated()) {
                    ws->m_renderOffset->setValueAndWarp(ws->visible() ? Vector2D{} : offset);
                    ws->m_alpha->setValueAndWarp(ws->visible() ? 1.F : alpha);
                }
                g_pHyprRenderer->damageMonitor(mon);
            }
        }
        ref.reset();
    }
    void settle(double x, double goal) {
        if (const auto ws = ref.lock()) {
            ws->m_forceRendering = forced;
            ws->m_alpha->setValueAndWarp(1.F);
            // Keep Hyprland's outgoing animation alive at the exact release position.
            // Warping here runs its end callback before the slide has finished.
            ws->m_renderOffset->setValue(Vector2D(x, 0.0));
            *ws->m_renderOffset = Vector2D(goal, 0.0);
        }
        ref.reset();
    }
};
Participant origin, neighbor;
// Switching away from an empty workspace can drop its last compositor
// reference during dispatch, before Lua calls finish(). Keep it through handoff.
PHLWORKSPACE swipeOrigin;
double shift = 0, span = 0;
void reset() { neighbor.restore(); origin.restore(); swipeOrigin.reset(); }

int preview(lua_State* L) {
    const auto from = luaL_checkinteger(L, 1);
    const auto to = luaL_checkinteger(L, 2);
    const double progress = luaL_checknumber(L, 3);
    const auto mon = Desktop::focusState()->monitor();
    if (g_pSessionLockManager->isSessionLocked() || !mon || !mon->m_enabled || !mon->m_activeWorkspace || mon->m_activeWorkspace->numberedID() != from ||
        !std::isfinite(progress) || !progress) {
        reset();
        return 0;
    }
    PHLWORKSPACE next;
    if (to > 0) {
        for (auto& ws : State::workspaceState()->workspacesCopy()) {
            if (ws && ws->numberedID() == to && ws->m_monitor == mon && !ws->visible()) {
                next = ws;
                break;
            }
        }
        if (!next) { reset(); return 0; }
    }
    span = std::copysign(mon->m_size.x, progress);
    shift = -span * std::min(1., std::abs(progress));
    if (next) neighbor.show(next, span + shift);
    else neighbor.restore();
    swipeOrigin = mon->m_activeWorkspace;
    origin.show(swipeOrigin, shift);
    g_pHyprRenderer->damageMonitor(mon);
    return 0;
}

int finish(lua_State* L) {
    const auto target = luaL_checkinteger(L, 1);
    const auto from = std::move(swipeOrigin);
    const auto mon = from ? from->m_monitor.lock() : nullptr;
    if (!mon || !mon->m_enabled || !mon->m_activeWorkspace) { reset(); return 0; }
    const auto active = mon->m_activeWorkspace;
    if (target > 0 && active->numberedID() == target && active != from) {
        origin.settle(shift, -span);
        if (neighbor.ref.lock() == active) neighbor.settle(span + shift, 0);
        else {
            neighbor.restore();
            // The empty destination already showed the wallpaper throughout the drag.
            // Do not start a second incoming slide/fade when the workspace is created.
            active->m_alpha->setValueAndWarp(1.F);
            active->m_renderOffset->setValueAndWarp(Vector2D{});
        }
    } else if (active == from) {
        origin.settle(shift, 0);
        neighbor.settle(span + shift, span);
    } else reset();
    g_pHyprRenderer->damageMonitor(mon);
    return 0;
}
}
APICALL EXPORT std::string PLUGIN_API_VERSION() { return HYPRLAND_API_VERSION; }
APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    if (std::string(__hyprland_api_get_hash()) != __hyprland_api_get_client_hash())
        throw std::runtime_error("Rebuild Vela Swipe for this Hyprland version");
    if (!HyprlandAPI::addLuaFunction(handle, "vela_swipe", "preview", preview) ||
        !HyprlandAPI::addLuaFunction(handle, "vela_swipe", "finish", finish))
        throw std::runtime_error("Cannot register Vela Swipe");
    return {"vela-swipe", "Interactive workspace previews in Dock order", "Vela", "1.0"};
}
APICALL EXPORT void PLUGIN_EXIT() { reset(); }
