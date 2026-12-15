# Top bar

The optional top panel. `PunchiTopBar` is the Quickshell host for one screen: a
`PanelWindow` anchored to the top edge that reserves the bar height and keeps a
transparent, input-masked screen allocation for the bar and its open popup.
`PunchiTopBarView` is the Qt Quick presentation and emits the intents the shell
forwards; `PunchiTopBarPopup` is the shared popup policy; the calendar and the
quick-controls card live in this module too.

`PunchiTopBarHost` composes `PunchiTopBarServices`, placement policies, and one
bar per screen in `PunchiPanelScreenPolicy.activeScreens` lazily inside a
`LazyLoader` only while `topBarEnabled` is on. The host retains Airplane Mode
restore state between mounts and gates pending heap cleanup on all menu and
top-panel popup surfaces being closed.
`adapters/kde/` owns every desktop call.
The settings switch is `PunchiTopBarSettingsCard` in `modules/settings/`.

Brightness, volume, media, removable storage, Do Not Disturb, Wi-Fi/Bluetooth
details and session actions are implemented in this module and documented in
`docs-public/features/top-panel.md`. The Punchi menu button opens the fullscreen
application menu owned by `modules/menu/`; notifications and additional widgets
remain planned.
