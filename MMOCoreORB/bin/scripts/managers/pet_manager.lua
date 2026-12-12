--[[
Copyright (C) 2007 <SWGEmu>

This File is part of Core3.
 
This program is free software; you can redistribute 
it and/or modify it under the terms of the GNU Lesser 
General Public License as published by the Free Software
Foundation; either version 2 of the License, 
or (at your option) any later version.
 
This program is distributed in the hope that it will be useful, 
but WITHOUT ANY WARRANTY; without even the implied warranty of 
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. 
See the GNU Lesser General Public License for
more details.
 
You should have received a copy of the GNU Lesser General 
Public License along with this program; if not, write to
the Free Software Foundation, Inc., 51 Franklin St, Fifth Floor, Boston, MA 02110-1301 USA
 
Linking Engine3 statically or dynamically with other modules 
is making a combined work based on Engine3. 
Thus, the terms and conditions of the GNU Lesser General Public License 
cover the whole combination.
 
In addition, as a special exception, the copyright holders of Engine3 
give you permission to combine Engine3 program with free software 
programs or libraries that are released under the GNU LGPL and with 
code included in the standard release of Core3 under the GNU LGPL 
license (or modified versions of such code, with unchanged license). 
You may copy and distribute such a system following the terms of the 
GNU LGPL for Engine3 and the licenses of the other code concerned, 
provided that you include the source code of that other code when 
and as the GNU LGPL requires distribution of source code.
 
Note that people who make modified versions of Engine3 are not obligated 
to grant this special exception for their modified versions; 
it is their choice whether to do so. The GNU Lesser General Public License 
gives permission to release a modified version without this exception; 
this exception also makes it possible to release a modified version 
which carries forward this exception.
--]]

--appearance filename, run speed, gallop speed multiplier, gallop duration (in seconds), gallop cooldown (in seconds)
-- NGE's speeds (mount_movement_speeds.tab, by the species' skeleton). The gallop multiplier is NGE's gallop speed / run speed.
-- Every appearance that can be trained as a mount (datatables/mount/valid_scale_range.iff) needs a row: without one, the
-- mount has its wild speed and /gallop does nothing.
mountSpeedData = {
	{"appearance/bantha_hue.sat", 12, 1.333, 180, 680},
	{"appearance/bol_hue.sat", 12.5, 1.26, 180, 660},
	{"appearance/bolotaur.sat", 12.5, 1.26, 180, 660},
	{"appearance/brackaset_hue.sat", 12.5, 1.24, 300, 780},
	{"appearance/carrion_spat_hue.sat", 12.5, 1.32, 180, 600},
	{"appearance/cu_pa_hue.sat", 11.8, 1.314, 180, 600},
	{"appearance/dewback_hue.sat", 12.5, 1.26, 180, 660},
	{"appearance/falumpaset_hue.sat", 12.5, 1.24, 300, 780},
	{"appearance/gronda_hue.sat", 12, 1.333, 180, 680},
	{"appearance/kaadu_hue.sat", 12.5, 1.32, 180, 600},
	{"appearance/kashyyyk_bantha.sat", 12, 1.333, 180, 680},
	{"appearance/nerf_hue.sat", 12.5, 1.28, 180, 680},
	{"appearance/snorbal_hue.sat", 12, 1.333, 180, 680},
	{"appearance/tauntaun_hue.sat", 11.8, 1.314, 180, 600},
	{"appearance/thune_hue.sat", 12, 1.333, 180, 680},
	{"appearance/varactyl.sat", 13.5, 1.222, 180, 600},
}
