--[[
	cargBags: An inventory framework addon for World of Warcraft

	Copyright (C) 2010  Constantin "Cargor" Schomburg <xconstruct@gmail.com>

	cargBags is free software; you can redistribute it and/or
	modify it under the terms of the GNU General Public License
	as published by the Free Software Foundation; either version 2
	of the License, or (at your option) any later version.

	cargBags is distributed in the hope that it will be useful,
	but WITHOUT ANY WARRANTY; without even the implied warranty of
	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
	GNU General Public License for more details.

	You should have received a copy of the GNU General Public License
	along with cargBags; if not, write to the Free Software
	Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.
	class-generation, helper-functions and the Blizzard-replacement.
]]
local parent, ns = ...
local global = C_AddOns.GetAddOnMetadata(parent, 'X-cargBags')

--- @class table
--  @name cargBags
--  This class provides the underlying fundamental functions, such as
--  class-generation, helper-functions and the Blizzard-replacement
local cargBags = CreateFrame("Button")

ns.cargBags = cargBags

local bagStrings = {
	reagentbag = { Enum.BagIndex.ReagentBag or 5 },
	normal = {
		Enum.BagIndex.Backpack or 0,
		Enum.BagIndex.Bag_1 or 1,
		Enum.BagIndex.Bag_2 or 2,
		Enum.BagIndex.Bag_3 or 3,
		Enum.BagIndex.Bag_4 or 4,
	},
	bank = {
		Enum.BagIndex.CharacterBankTab_1 or 6,
		Enum.BagIndex.CharacterBankTab_2 or 7,
		Enum.BagIndex.CharacterBankTab_3 or 8,
		Enum.BagIndex.CharacterBankTab_4 or 9,
		Enum.BagIndex.CharacterBankTab_5 or 10,
		Enum.BagIndex.CharacterBankTab_6 or 11,
	},
	accountbank = {
		Enum.BagIndex.AccountBankTab_1 or 15,
		Enum.BagIndex.AccountBankTab_2 or 16,
		Enum.BagIndex.AccountBankTab_3 or 17,
		Enum.BagIndex.AccountBankTab_4 or 18,
		Enum.BagIndex.AccountBankTab_5 or 19,
	},
}
bagStrings.bags = { unpack(bagStrings.normal) }
table.insert(bagStrings.bags, bagStrings.reagentbag[1])
cargBags.BagStrings = bagStrings

if(global) then
	_G[global] = cargBags
end

cargBags.classes = {} --- <table> Holds all classes by their name
cargBags.itemKeys = {} --- <table> Holds all ItemKeys by their name

local widgets = setmetatable({}, {__index = function(self, widget)
	self[widget] = getmetatable(CreateFrame(widget))
	return self[widget]
end})

--- Creates a new class
--  @param name <string> The name of the class
--  @param parent <string> The class which should be inherited [optional]
--  @param widget <string> The widget type of the class
--  @return class <table> The prototype of the class
function cargBags:NewClass(name, parent, widget)
	if(self.classes[name]) then return end
	parent = parent and self.classes[parent]
	local class = setmetatable({}, parent or (widget and widgets[widget]))
	class.__index = class
	class._parent = parent
	self.classes[name] = class
	return class
end

--- Creates a new instance of the class 'Implementation'
--  @param name <string> The name of the implementation
--  @return instance <Implementation> The new instance
function cargBags:NewImplementation(name)
	return self.classes.Implementation:New(name)
end

--- Fetches an existing Implementation
--  @param name <string> The name of the implementation
--  @return instance <Implementation> The instance (or 'nil' if not found)
function cargBags:GetImplementation(name)
	return self.classes.Implementation:Get(name)
end

-- A hidden parent prevents display but leaves IsBagOpen() true until Hide().
local function resetBlizzardBags(impl)
	if impl:IsShown() then return end -- UIParent was hidden
	ContainerFrameCombinedBags:Hide()
	for _, frame in ipairs(ContainerFrameContainer.ContainerFrames) do
		frame:Hide()
	end
end

-- Direct requests from bank and trade events supersede pending bag hooks.
function cargBags:SetBagsShown(shown)
	self:SetScript("OnUpdate", nil)
	if not shown and not self.blizzard:IsShown() then
		resetBlizzardBags(self.blizzard) -- pending open cancelled before OnShow
	else
		self.blizzard:SetShown(shown)
	end
end

-- OpenAllBags can call ToggleBackpack, and ToggleAllBags can call OpenBag.
-- Only apply the outermost request, after its post-hook has run.
local function applyBagRequest(self)
	self:SetBagsShown(self.showBags)
end

local function requestBags(shown)
	cargBags.showBags = shown
	cargBags:SetScript("OnUpdate", applyBagRequest)
end

local function openBag() requestBags(true) end
local function toggleBag() requestBags(not cargBags.blizzard:IsShown()) end
local function closeBag() requestBags(false) end

-- A hidden parent suppresses Blizzard's OnShow/OnHide sounds and item updates.
-- Fullscreen panels reparent both types of bag frames.
local function hideBlizzardBags()
	ContainerFrameContainer:Hide()
	ContainerFrameCombinedBags:SetParent(ContainerFrameContainer)
	for _, frame in ipairs(ContainerFrameContainer.ContainerFrames) do
		frame:SetParent(ContainerFrameContainer)
	end
end

--- Hooks Blizzard's bag functions without tainting MailFrame_Show's PerformEmote.
--  @param name <string> The name of the implementation [optional]
function cargBags:ReplaceBlizzard(name)
	local impl = name and cargBags:GetImplementation(name) or self.blizzard
	self.blizzard = impl

	hideBlizzardBags()
	impl:HookScript("OnHide", resetBlizzardBags)
	hooksecurefunc("ContainerFrame_SetFullScreenFrame", hideBlizzardBags)
	hooksecurefunc("ContainerFrame_ClearFullScreenFrame", hideBlizzardBags)

	hooksecurefunc("ToggleAllBags", toggleBag)
	hooksecurefunc("ToggleBag", toggleBag)
	hooksecurefunc("ToggleBackpack", toggleBag)

	hooksecurefunc("OpenAllBags", openBag)
	hooksecurefunc("OpenBackpack", openBag)
	hooksecurefunc("OpenBag", openBag)
	hooksecurefunc("CloseAllBags", closeBag)
	hooksecurefunc("CloseBackpack", closeBag)

	BankFrame:UnregisterAllEvents()
end

--- Flags the implementation to handle Blizzards Bag-Toggle-Functions
--  @param implementation <Implementation>
function cargBags:RegisterBlizzard(implementation)
	self.blizzard = implementation

	if(IsLoggedIn()) then
		self:ReplaceBlizzard(self.blizzard)
	else
		self:RegisterEvent("PLAYER_LOGIN")
	end
end

--- Fires an event for all implementations
--  @param force <bool> even update hidden ones [optional]
--  @param event <string> the name of the event [default: "BAG_UPDATE"]
--  @param ... arguments of the event [optional]
function cargBags:FireEvent(force, event, ...)
	for _, impl in pairs(self.classes.Implementation.instances) do
		if(force or impl:IsShown()) then
			impl:OnEvent(event or "BAG_UPDATE", ...)
		end
	end
end

cargBags:RegisterEvent("BANKFRAME_OPENED")
cargBags:RegisterEvent("BANKFRAME_CLOSED")

cargBags:SetScript("OnEvent", function(self, event)
	if(not self.blizzard) then return end

	local impl = self.blizzard

	if(event == "PLAYER_LOGIN") then
		self:ReplaceBlizzard(impl)
	elseif(event == "BANKFRAME_OPENED") then
		self.atBank = true
		self:SetBagsShown(true)

		if(impl.OnBankOpened) then
			impl:OnBankOpened()
		end
	elseif(event == "BANKFRAME_CLOSED") then
		self.atBank = nil
		self:SetBagsShown(false)

		if(impl.OnBankClosed) then
			impl:OnBankClosed()
		end
	end
end)

local handlerFuncs = setmetatable({}, {__index=function(self, handler)
	self[handler] = function(self, ...) return self[handler] and self[handler](self, ...) end
	return self[handler]
end})

--- Sets a number of script handlers by redirecting them to the members function, e.g. self:OnEvent(self, ...)
--  @param self <frame>
--  @param ... <string> A number of script handlers
function cargBags.SetScriptHandlers(self, ...)
	for i=1, select("#", ...) do
		local handler = select(i, ...)
		self:SetScript(handler, handlerFuncs[handler])
	end
end

--- Gets the bagSlot-index of a bagID-slotID-pair
--  @param bagID <number>
--  @param slotID <number>
--  @return bagSlot <number>
function cargBags.ToBagSlot(bagID, slotID)
	return bagID*100+slotID
end


--- Gets the bagID-slotID-pair of a bagSlot-index
--  @param bagSlot <number>
--  @return bagID <number>
--  @return bagSlot <number>
function cargBags.FromBagSlot(bagSlot)
	return floor(bagSlot/100), bagSlot % 100
end

--- Creates a new item table which has access to ItemKeys
--  @return itemTable <table>
local m_item = {__index = function(i,k) return cargBags.itemKeys[k] and cargBags.itemKeys[k](i,k) end}
function cargBags:NewItemTable()
	return setmetatable({}, m_item)
end

