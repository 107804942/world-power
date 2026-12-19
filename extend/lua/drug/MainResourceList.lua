-- Resource Generator V4.0 (兼容原版地图：地图就绪后生成 + 逐资源容错)

include("Rog_SaveUtils"); MY_MOD_NAME = "世界强权";
include("MainResGenerator.lua");

local m_bResourceGenerationDone = false;

local function IsResourceGenerationCompleted()
	local pPlayer = Players[Game.GetActivePlayer()];
	if pPlayer ~= nil then
		local ok, val = pcall(load, pPlayer, "Resources_Generation_Completed");
		if ok and (val == 1 or val == "1" or val == "bTrue" or val == true) then
			return true;
		end
	end
	local ok, val = pcall(load, "GAME", "Resources_Generation_Completed");
	if ok and (val == 1 or val == "1" or val == "bTrue" or val == true) then
		return true;
	end
	return false;
end

local function MarkResourceGenerationCompleted()
	local pPlayer = Players[Game.GetActivePlayer()];
	if pPlayer ~= nil then
		pcall(save, pPlayer, "Resources_Generation_Completed", 1);
	end
	pcall(save, "GAME", "Resources_Generation_Completed", 1);
end

--------------------------------------------------------------
-- To disable the generation of a resource, comment out its line below:
-- To comment a line in Lua, add 2 dashes behind it

local ResourceList = {
	{ "RESOURCE_BARLEY", {"TERRAIN_DESERT", "TERRAIN_TUNDRA", "TERRAIN_SNOW", "FEATURE_FOREST", "FEATURE_JUNGLE", "FEATURE_MARSH","FEATURE_RETBA",}  }, --大麦
	{ "RESOURCE_SANPEDRO", {"FEATURE_OASIS"} }, --圣佩德罗
	{ "RESOURCE_TEQUILA", {"FEATURE_OASIS"} }, --龙舌兰酒
	{ "RESOURCE_TITANIUM", {"FEATURE_OASIS"} }, --钛
	{ "RESOURCE_FLAX", {"FEATURE_FOREST", "FEATURE_JUNGLE", "FEATURE_OASIS"} }, --亚麻
	{ "RESOURCE_LUMBER", {"TERRAIN_DESERT", "TERRAIN_TUNDRA", "TERRAIN_SNOW"}  }, --木材
	{ "RESOURCE_RASPBERRYZ", {"TERRAIN_DESERT", "TERRAIN_TUNDRA", "TERRAIN_SNOW"}  }, --浆果
	{ "RESOURCE_SAFFRON", {"TERRAIN_DESERT", "TERRAIN_TUNDRA", "FEATURE_OASIS","TERRAIN_SNOW"}  }, --藏红花
	{ "RESOURCE_SULFUR", {"FEATURE_OASIS"} }, --硫磺
	{ "RESOURCE_LAVENDER", {"TERRAIN_DESERT", "TERRAIN_TUNDRA", "TERRAIN_SNOW", "FEATURE_FOREST", "FEATURE_JUNGLE", "FEATURE_MARSH"}  }, --薰衣草
};

function GenerateModResources()
	if m_bResourceGenerationDone then
		return;
	end
	local iActivePlayer = Game.GetActivePlayer();
	if iActivePlayer == nil or iActivePlayer < 0 or Players[iActivePlayer] == nil then
		return;
	end
	local Xmax, Ymax = Map.GetGridSize();
	if not Xmax or not Ymax or Xmax <= 0 or Ymax <= 0 then
		return;
	end
	if IsResourceGenerationCompleted() then
		m_bResourceGenerationDone = true;
		return;
	end
	m_bResourceGenerationDone = true;
	for i = 1, #ResourceList do
		local entry = ResourceList[i];
		local ok, err = pcall(OnMapResourceGenerator, entry[1], entry[2]);
		if not ok then
			print("MainResourceList: Error generating " .. tostring(entry[1]) .. ": " .. tostring(err));
		end
	end
	MarkResourceGenerationCompleted();
end

--------------------------------------------------------------
-- 部分原版地图（预置地图/剧本等）在 InGameUIAddin 加载时地图可能尚未就绪，
-- 延迟到加载流程完成后再生成；已生成过则不会重复执行。
Events.SequenceGameInitComplete.Add(function() GenerateModResources(); end);
Events.LoadScreenClose.Add(function() GenerateModResources(); end);

--------------------------------------------------------------
-- 第一回合兜底一次（正常情况下此前已生成，不会重复执行）
GameEvents.PlayerDoTurn.Add(function(iPlayer, iTurn) GenerateModResources(); end);

--------------------------------------------------------------
-- 若加载脚本时地图已经就绪（普通随机地图），则立即生成
GenerateModResources();
