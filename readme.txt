Station Module Loadout / 空间站模块配置
======================================

Tired of setting turrets and shields on hundreds of station modules one by one? Annoyed that vanilla loadouts often leave your modules without turrets? This mod might be for you.

Author / 作者: EterTaIn9_
Version: 1.30 (2026-12-19)

WHAT IT DOES / 作用
-------------------
Adds a panel to the left side of the vanilla station build menu. Pick a turret,
a shield, or both, press Apply, and every module of the station that can take
that equipment gets it, in every slot.

在空间站建造菜单左侧新增一个面板。选择炮塔、护盾（或两者），按"应用"，
空间站上所有能安装该装备的模块都会装上。

USING IT / 用法
---------------
1. Open the build menu on a station you own (信息 > 配置, or the map's build
   button on your own station).
2. The panel starts hidden. Click the square button at the bottom of the left
   icon bar to show it. The panel is on the left, where the module browser
   normally sits, and starts one title bar lower than that region's top edge so
   that other build-menu mods drawing in the same region (GHOSTau's Station
   Planner, for one) keep their own controls reachable. Choose the turret
   and/or shield.
   - Only equipment you own blueprints for is listed.
   - Only equipment that fits at least one module of this station is listed.
3. Press Apply (应用). By default only empty slots are filled. The list shows
   the modules affected and their slot counts.
   - Tick Replace all (全部替换) to overwrite equipment that is already
     installed: every compatible slot is set to the chosen equipment and
     filled.
   - While Replace all is ticked, both dropdowns also offer Clear (清空); it
     removes all turrets and/or shields from every module of the station and
     needs no blueprint.
4. Confirm the module changes with the game's own button, exactly as after any
   hand edit. The game prices the equipment and your builder builds it.

LANGUAGES / 语言
----------------
All 16 languages X4: Foundations ships: English, German, French, Spanish,
Italian, Russian, Czech, Polish, Portuguese (Brazil), Japanese, Korean,
Simplified Chinese, Traditional Chinese, Turkish, Bulgarian and Ukrainian.
t/0001.xml is the language-independent English fallback and is loaded for every
language, so a language without its own file shows English, never ReadText.
英语、德语、法语、西班牙语、意大利语、俄语、捷克语、波兰语、葡萄牙语（巴西）、
日语、韩语、简体中文、繁体中文、土耳其语、保加利亚语、乌克兰语（游戏自带的全部 16 种语言）。
t/0001.xml 是无语言后缀的英文回退文件，对任何语言都会加载；没有独立语言文件时显示
英文而不是 ReadText。
名词（炮塔/护盾/模块/应用/数量/确认模块改变）直接取自游戏自带的文本，所以和建造菜单里的用词一致。

INSTALL / 安装
--------------
Copy this folder into
  <X4 install>\extensions\station_module_loadout\
and start the game. No other mod is required.

NOTES / 说明
------------
- Nothing is written to the savegame. The panel edits the station's
  construction plan, which the savegame already stores, so removing the mod
  leaves the station as it is.
- Replace all off: only empty groups are filled, each across all its slots.
  Replace all on: every compatible group is replaced and filled across all its
  slots. Clear empties every group of that kind.
- Ammo, drones and every other part of a module's loadout are left untouched.
- Nothing is applied until you confirm the module changes, so cancelling the
  menu changes nothing.
- The panel starts hidden. Hidden/shown lasts for the game session, not across
  restarts. While hidden nothing at all is drawn, so the whole left region goes
  back to whatever else uses it.
- Log lines are prefixed "X4SML|" in the debug log (debuglog.txt).
- The Lua publishes a single global, `x4sml`; all helpers are prefixed x4sml_ /
  X4SML_, the frame border is "x4sml_panel" and the text page is 20261212.

CREDITS / 致谢
--------------
- UI technique: GHOSTau, author of GHOSTau's Station Planner, Designer &
  Optimiser. The way this mod puts a panel into the station build menu follows
  his approach, rebuilt with his permission. All functions and variables were
  renamed, and the two mods are made to work together when both are active.
  Original mod:
  https://steamcommunity.com/sharedfiles/filedetails/?id=3777272604
- Created with DeepSeek AI (the code and text of this mod were created with
  DeepSeek's help).

SOURCE / 源码
-------------
https://github.com/Misaka19090Wing/X4_station_module_loadout

LICENSE / 许可
--------------
MIT License, Copyright (c) 2026 EterTaIn9_. See the LICENSE and NOTICE files in
the source repository. It covers only the files written by EterTaIn9_; no code
from GHOSTau's mod is included, and copying from his mod still needs his
permission.
本扩展采用 MIT 许可，仅覆盖由 EterTaIn9_ 编写的文件；未包含 GHOSTau 原 mod 的
任何代码，复制原作者的代码仍需其许可。

FUTURE UPDATES / 后续更新
-------------------------
I may stop updating this mod. If a new game version breaks it and I have not
updated it within one month of that incompatibility, anyone is welcome to
modify and update it. Any code that involves the original UI author's approach
must still request that author's permission first.

我之后可能不再更新此 mod。如果新版本游戏导致它不兼容，且我在不兼容后一个月内
没有更新，欢迎任何人对本 mod 进行修改和更新。其中涉及 UI 原作者做法的代码，
必须先征得原作者同意。
