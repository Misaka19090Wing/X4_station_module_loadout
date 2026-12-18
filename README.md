# Station Module Loadout

![Station Module Loadout cover](SLM.png)

> Tired of setting turrets and shields on hundreds of station modules one by one? Annoyed that vanilla loadouts often leave your modules without turrets? This mod might be for you.

An extension for **X4: Foundations** that sets the turrets and shields of every
module of a station at once, from inside the vanilla station build menu.

- **Author:** EterTaIn9_
- **Version:** 1.30
- **Source:** https://github.com/Misaka19090Wing/X4_station_module_loadout
- **UI technique by:** GHOSTau (see [Credits](#credits))
- **Requires:** X4: Foundations (base game). No other mods, no DLC.
- **Languages:** all 16 shipped with X4: Foundations: English, German, French, Spanish, Italian, Russian, Czech, Polish, Portuguese (Brazil), Japanese, Korean, Simplified Chinese, Traditional Chinese, Turkish, Bulgarian, Ukrainian. A language without its own file falls back to the English base text.

## What it does

Station modules with turret and shield hardpoints are edited one module at a
time in the build menu. This extension adds a panel that applies one turret
and/or one shield to every module of the station that can take it.

1. Open the build menu on a station you own.
2. The panel starts hidden. Click the square button at the bottom of the left
   icon bar to show it.
3. Choose a turret, a shield, or both. Only equipment you own blueprints for is
   listed, and only where it fits at least one module of this station.
4. Press **Apply**. By default only empty slots are filled.
5. Tick **Replace all** to overwrite equipment that is already installed: every
   compatible slot is then set to the chosen equipment and filled. While it is
   ticked, both dropdowns also offer **Clear**, which removes all turrets and/or
   shields from every module of the station.
6. Confirm the module changes with the game's own button, as after any hand
   edit. The game prices the equipment and your builder builds it.

Details:

- Replace all off: only empty groups are filled, each across all its slots.
  Replace all on: every compatible group is replaced and filled across all its
  slots. Clear empties every group of that kind and needs no blueprint.
- Ammo, drones and every other part of a module's loadout are left untouched.
- Nothing is applied until you confirm the module changes, so cancelling the
  menu changes nothing.
- Nothing is stored in the savegame: the panel only writes into the station's
  own construction plan, so removing the extension leaves the station as it is.
- The show/hide state lasts for the current game session.
- The panel is designed to run alongside *GHOSTau's Station Planner, Designer &
  Optimiser*: it starts hidden, sits below the top of the left build-menu
  region and removes its own widget by identity, so both mods can be active at
  the same time.

## Layout

```
content.xml          extension manifest, Workshop description, author
ui.xml               UI addon: menus environment, dependencies on the two
                     vanilla addons (ego_detailmonitor, ego_detailmonitorhelper)
ui/ml_fitter.lua     the whole extension (panel, plan reads/writes, left-bar
                     toggle, menu hooks)
t/0001.xml           English fallback strings
t/0001-l007.xml      Russian
t/0001-l033.xml      French
t/0001-l034.xml      Spanish
t/0001-l039.xml      Italian
t/0001-l049.xml      German
t/0001-l086.xml      Simplified Chinese
readme.txt           in-game/extensions-folder readme (English + Chinese)
```

There is no build step: the folder *is* the extension.

## Install

Copy the folder into

```
<X4 install>/extensions/station_module_loadout/
```

and start the game.

## Notes for maintenance

- The extension has no Mission Director script and stores no savegame data. It
  edits the station's construction plan through the C API calls vanilla's own
  loadout editor uses (`UpdateConstructionMapItemLoadout` and friends); the
  player's normal *Confirm module changes* step does the rest.
- The Lua publishes one global, `x4sml`. Every helper is a chunk local prefixed
  `x4sml_` / `X4SML_`, the menu guard field is `x4sml_armed`, the frame border
  is `x4sml_panel`, the log prefix is `X4SML|` and the text page is `20261212`.
- Log lines go to `debuglog.txt` with the `X4SML|` prefix.
- For a Steam Workshop release: `content.xml` currently has
  `id="station_module_loadout"`. Set it to `ws_<Steam Workshop item id>` at the
  first upload and leave it alone afterwards, so later updates land on the same
  Workshop item.

## Credits

- **UI technique:** GHOSTau, author of *GHOSTau's Station Planner, Designer &
  Optimiser* (<https://steamcommunity.com/sharedfiles/filedetails/?id=3777272604>).
  The way this extension puts a panel into the station configuration screen
  follows his approach, rebuilt with his permission. All functions and
  variables were renamed, and both mods are made to work together when active
  at the same time.
- **Created with:** DeepSeek AI — the code and text of this extension were
  created with DeepSeek's help.

## Future updates

I may stop updating this mod. If a new game version breaks it and I have not
updated it within one month of that incompatibility, anyone is welcome to
modify and update it. Any code that involves the original UI author's approach
must still request that author's permission first.

## License

MIT (see [LICENSE](LICENSE) and [NOTICE](NOTICE)). It covers only the files in
this repository, written by EterTaIn9_. The license grants no rights to
GHOSTau's own mod: no code from his mod is included here, and copying from his
mod still needs his permission.

## 中文说明

X4: 基石（X4: Foundations）扩展：在空间站建造菜单里一次性设置全站所有模块的
炮塔与护盾。

- 作者：EterTaIn9_
- 源码：<https://github.com/Misaka19090Wing/X4_station_module_loadout>
- 语言：覆盖 X4 自带的全部 16 种语言；没有独立语言文件的语言回退到英文基础文本（`t/0001.xml`），不会出现 ReadText。
- 安装：把整个文件夹复制到 `<X4 安装目录>/extensions/station_module_loadout/`
- 用法：打开己方空间站的建造菜单，点击左侧图标栏底部的方块按钮显示面板，选择
  炮塔和护盾，按"应用"，然后照常确认模块改变。面板默认隐藏。
- 默认只填充空槽位；勾选"全部替换"后会连同已安装的装备一起替换并填满槽位，
  此时两个下拉框还会提供"清空"选项，应用后清空所有模块的炮塔和/或护盾。
- 兼容：面板默认隐藏且整体下移一行，并把自己的表格控件按对象身份移除，因此可以与
  GHOSTau's Station Planner 同时启用。
- 数据：不写入存档，只修改空间站自身的建造计划；卸载后空间站保持原样。
- 致谢：面板注入方式沿用 GHOSTau（GHOSTau's Station Planner, Designer &
  Optimiser）的做法，已获原作者同意并重命名了全部函数与变量；本扩展使用
  DeepSeek 创作。
- 后续更新：我之后可能不再更新此 mod。如果新版本游戏导致它不兼容，且我在不兼容后
  一个月内没有更新，欢迎任何人对本 mod 进行修改和更新。其中涉及 UI 原作者做法的
  代码，必须先征得原作者同意。
- 许可证：MIT（见 LICENSE 和 NOTICE），仅覆盖由 EterTaIn9_ 编写的文件，不包含也不
  授予 GHOSTau 原 mod 代码的任何权利。
