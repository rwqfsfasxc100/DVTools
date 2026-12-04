# [license]
# SPDX-License-Identifier: LicenseRef-Proprietary
# Copyright © 2026 __hev (Benjamin Buckhurst). All Rights Reserved.
# 
# Redistribution and use in source and binary forms, with or without modification,
# are permitted provided that all following conditions are met:
# 
# 1. Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.
# 
# 2. Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer
# in the documentation and/or other materials provided with the distribution.
# 
# 3. Neither the name of the copyright holder nor the names of its contributors may be used to endorse or promote products
# derived from this software without specific prior written permission.
# 
# 4. The source code and the binary form, and any modifications made to them may not be used for the purpose of input data, reference code snippets and/or files, OR used in the training of, or improvement of machine learning algorithms,
# including but not limited to artificial intelligence, natural language processing, or data mining. This condition applies to any derivatives,
# modifications, or updates based on the Software code. Any usage of the source code or the binary form may not be present in any form as data fed, inputted, or provided to an AI, or present in any AI-training dataset is considered a breach of this License.
# 
# 5. Any projects deriving work from this project MUST include a copy of this license and all other license and/or copyright agreements posed within other source material,
# all of which must be followed to its entirety. Failure to follow these licenses prohibit all modification and redistribution of the material until all licensing has been reinstated.
# 
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS “AS IS” AND ANY EXPRESS OR IMPLIED WARRANTIES,
# INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
# IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY,
# OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS;
# OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
# OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE,
# EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
# [/license]

extends Node
tool

var config:Dictionary = {
	"driver_tag_discovery_preference":0,
	"use_specific_tags":PoolStringArray(),
	
}

var discovered_drivers:Array = [] setget setDisDrivers , getDisDrivers
var discovered_manifests:Array = [] setget , getDisManifests
var drivers_by_type:Dictionary = {} setget , getDT

var current_tooltips:Dictionary = {}

var plugin_script

var tag_data_cache : Dictionary = {}


func rescan_fs():
	if plugin_script:
		plugin_script.rescan_fs()

func setDisDrivers(how:Array):
	if how:
		drivers_by_type.clear()
		for driver in how:
			var file = driver.get_file()
			if not file in drivers_by_type:
				drivers_by_type[file] = []
			drivers_by_type[file].append(driver)
		discovered_drivers = how

func getDisDrivers():
	if not discovered_drivers:
		recheck_fs()
	return discovered_drivers

func getDisManifests():
	if not discovered_manifests:
		recheck_fs()
	return discovered_manifests

func getDT():
	if not drivers_by_type:
		setDisDrivers(self.discovered_drivers)
	return drivers_by_type

var file:File = File.new()
var directory:Directory = Directory.new()

var cache_directory:String = "user://cache/.DVTools_Cache/"
func init_settings():
	var cfg = ConfigFile.new()
	if not directory.dir_exists(cache_directory):
		directory.make_dir_recursive(cache_directory)
	if not file.file_exists(cache_directory + "settings.cfg"):
		saveConfig()
	cfg.load(cache_directory + "settings.cfg")
	for i in cfg.get_section_keys("settings"):
		config[i] = cfg.get_value("settings",i,config.get(i,null))
	file.open("res://HevLib/pointers.gd",File.READ)
	var text : String = file.get_as_text(true)
	file.close()
	if "\"res://HevLib/scripts/hardcoded_data.dat\"" in text:
		var size : int = text.get_slice("\"res://HevLib/scripts/hardcoded_data.dat\"",1).get_slice("\n",1).get_slice("decompress(",1).get_slice(",",0).hex_to_int()
		file.open("res://HevLib/scripts/hardcoded_data.dat",File.READ)
		tag_data_cache = bytes2var(file.get_buffer(file.get_len()).decompress(size,1))
		file.close()
	
	recheck_fs()
	fetch_tooltips_file()

func get_value(setting:String):
	return config.get(setting,null)

func set_value(setting:String,value):
	config[setting] = value

func saveConfig():
	var cfg = ConfigFile.new()
	for i in config:
		cfg.set_value("settings",i,config[i])
	cfg.save(cache_directory + "settings.cfg")


var driver_directories = PoolStringArray([
	"HEVLIB_EQUIPMENT_DRIVER_TAGS",
	"HEVLIB_MENU",
	"HEVLIB_MINERAL_DRIVER_TAGS",
	"HEVLIB_DRIVERS",
])

func recheck_fs():
	var drivers = []
	var manifests = []
	var baseDir = __fetch_folder_files("res://")
	for first in baseDir:
		if first.ends_with("/"):
			var second = __fetch_folder_files(first)
			for i in second:
				var ftl:String = i.get_file().to_lower()
				if i.ends_with("/") and i.split("/",false)[2] in driver_directories:
					drivers.append_array(__fetch_folder_files(i,false))
				elif ftl.begins_with("mod") and ftl.ends_with("manifest"):
					manifests.append(i)
	if drivers:
		discovered_drivers = drivers
	if manifests:
		discovered_manifests = manifests

func fetch_tooltips_file():
	file.open("res://addons/DVTools/resource_handling/TooltipDocumentation/tooltips.json",File.READ)
	var jout = JSON.parse(file.get_as_text(true))
	file.close()
	if jout.error == OK:
		current_tooltips = jout.result
	$TooltipsFetch.request("https://raw.githubusercontent.com/rwqfsfasxc100/DVTools/refs/heads/main/resource_handling/TooltipDocumentation/tooltips.json")

var upgrades_slots = PoolStringArray()

func get_upgrades_slots():
	if upgrades_slots.empty():
		file.open("res://enceladus/Upgrades.tscn",File.READ)
		var data:String = file.get_as_text(true)
		file.close()
		var last_node_name = ""
		var node_counter = 0
		for i in data.split("\n"):
			if i.begins_with("["):
				if "parent=\"VB/MarginContainer/ScrollContainer/MarginContainer/Items\"" in i:
					last_node_name = i.split("\"")[1]
					node_counter = 0
				elif last_node_name and node_counter < 2 and "parent=\"VB/MarginContainer/ScrollContainer/MarginContainer/Items/%s/VBoxContainer\"" % last_node_name in i:
					node_counter += 1
				if node_counter > 1 and not last_node_name in upgrades_slots:
					upgrades_slots.append(last_node_name)
#		var UpgradeMenu : Node = load("res://enceladus/Upgrades.tscn").instance()
#		var nodes_parent:Node = UpgradeMenu.get_node("VB/MarginContainer/ScrollContainer/MarginContainer/Items")
#		var vanilla_slot_names : Array = []
#		var vanilla_slot_types : Dictionary = {}
#
#		for slot in nodes_parent.get_children():
#			var children : Array = slot.get_node("VBoxContainer").get_children()
#			if children.size() < 2:
#				continue
#			var iname:String = slot.name
	return upgrades_slots


func __fetch_folder_files(folder: String, showFolders: bool = true, returnFullPath: bool = true) -> Array:
	var fileList : PoolStringArray = PoolStringArray()
	if not folder.ends_with("/"):
		folder += "/"
	if not directory.dir_exists(folder):
		return []
	directory.open(folder)
	directory.list_dir_begin(true)
	while true:
		var fileName : String = directory.get_next()
		var capture:bool = true
		if fileName.ends_with("/"):
			capture = false
		if fileName == "." or fileName == "..":
			capture = false
		if capture:
			if not fileName:
				break
			if directory.current_is_dir():
				if not showFolders:
					continue
				if not fileName.ends_with("/"):
					fileName = fileName + "/"
			if returnFullPath:
				fileName = folder + fileName
			fileList.append(fileName)
	return Array(fileList)

func _on_TooltipsFetch_request_completed(result, response_code, headers, body):
	if result == 200 and file.file_exists("user://cache/.DVTools_Cache/tooltips.json"):
		file.open("user://cache/.DVTools_Cache/tooltips.json",File.READ)
		var jout = JSON.parse(file.get_as_text(true))
		file.close()
		if jout.error == OK:
			current_tooltips = jout.result
			return
	file.open("res://addons/DVTools/resource_handling/TooltipDocumentation/tooltips.json",File.READ)
	var jout = JSON.parse(file.get_as_text(true))
	file.close()
	if jout.error == OK:
		current_tooltips = jout.result
