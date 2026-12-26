local _, ns = ...
local B, C, L, DB = unpack(ns)

local module = B:RegisterModule("Bags")
local cargBags = ns.cargBags
local ipairs, strmatch, unpack, ceil = ipairs, string.match, unpack, math.ceil
local C_NewItems_IsNewItem, C_NewItems_RemoveNewItem, C_Timer_After = C_NewItems.IsNewItem, C_NewItems.RemoveNewItem, C_Timer.After
local C_AzeriteEmpoweredItem_IsAzeriteEmpoweredItemByID = C_AzeriteEmpoweredItem.IsAzeriteEmpoweredItemByID
local C_Soulbinds_IsItemConduitByItemInfo = C_Soulbinds.IsItemConduitByItemInfo
local IsControlKeyDown, IsAltKeyDown, DeleteCursorItem = IsControlKeyDown, IsAltKeyDown, DeleteCursorItem
local GetContainerItemID = C_Container.GetContainerItemID
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local SortBags = C_Container.SortBags
local SortBankBags = C_Container.SortBankBags
local PickupContainerItem = C_Container.PickupContainerItem
local SplitContainerItem = C_Container.SplitContainerItem
local IsAddOnLoaded = C_AddOns.IsAddOnLoaded
local CHAR_BANK_TYPE = Enum.BankType.Character or 0
local ACCOUNT_BANK_TYPE = Enum.BankType.Account or 2

local sortCache = {}
function module:ReverseSort()
	for bag = 0, 4 do
		local numSlots = GetContainerNumSlots(bag)
		for slot = 1, numSlots do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local texture = info and info.iconFileID
			local locked = info and info.isLocked
			if (slot <= numSlots/2) and texture and not locked and not sortCache["b"..bag.."s"..slot] then
				PickupContainerItem(bag, slot)
				PickupContainerItem(bag, numSlots+1 - slot)
				sortCache["b"..bag.."s"..slot] = true
			end
		end
	end

	module.Bags.isSorting = false
	module:UpdateAllBags()
end

local function CheckForBagReagent(name)
	return not (name == "BagReagent" and GetContainerNumSlots(5) == 0)
end

-- 分类滚动列表
local categoryScroll = {}	-- [bagType] = { scroll, child }
local compactLayout
local anchorCache = {}

local function HasContainerItems(container)
	return #container.buttons > 0 or (container.freeSlot and container.freeSlot:IsShown())
end

local function UpdateClassicLayout(parent, bags, bagType)
	wipe(anchorCache)
	local index = 1
	local perRow = C.db["Bags"][bagType == "Bag" and "BagsPerRow" or "BankPerRow"]
	anchorCache[index] = parent

	for _, container in ipairs(bags) do
		if HasContainerItems(container) and CheckForBagReagent(container.name) then
			container:Show()
			index = index + 1
			container:ClearAllPoints()
			if bagType == "Bag" then
				if (index-1) % perRow == 0 then
					container:SetPoint("BOTTOMRIGHT", anchorCache[index-perRow], "BOTTOMLEFT", -5, 0)
				else
					container:SetPoint("BOTTOMLEFT", anchorCache[index-1], "TOPLEFT", 0, 5)
				end
			elseif index <= perRow then
				container:SetPoint("BOTTOMLEFT", anchorCache[index-1], "TOPLEFT", 0, 5)
			elseif index == perRow+1 then
				container:SetPoint("TOPLEFT", anchorCache[index-1], "TOPRIGHT", 5, 0)
			elseif (index-1) % perRow == 0 then
				container:SetPoint("TOPLEFT", anchorCache[index-perRow], "TOPRIGHT", 5, 0)
			else
				container:SetPoint("TOPLEFT", anchorCache[index-1], "BOTTOMLEFT", 0, -5)
			end
			anchorCache[index] = container
		else
			container:Hide()
		end
	end
end

local function GetCategoryScroll(bagType)
	return categoryScroll[bagType]
end

-- 为分类 container 创建标题文字（仅分类名）
function module:CreateCategoryHeader(container, label)
	local title = B.CreateFS(container, 14, label, true, "TOPLEFT", 5, -8)

	container.header = { title = title }
	return container.header
end

-- 分类滚动容器：原生滚动条，4px 命中区 + 2px 细滑块
function module:CreateCategoryScroll(parent, bagType)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	-- 工具栏固定在主容器顶部，只有下方的物品区域滚动。
	scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -38)
	scroll:SetHeight(400)
	B.SetBD(scroll)

	local child = CreateFrame("Frame", nil, scroll)
	child:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
	scroll:SetScrollChild(child)
	scroll:EnableMouseWheel(true)

	local scrollBar = CreateFrame("EventFrame", nil, scroll, "MinimalScrollBar")
	scrollBar:SetWidth(8)
	scrollBar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -1, -2)
	scrollBar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -1, 2)
	scrollBar:SetFrameLevel(scroll:GetFrameLevel() + 5)
	scrollBar.minThumbExtent = 20
	scrollBar.Back:Hide()
	scrollBar.Forward:Hide()
	scroll.ScrollBar = scrollBar

	local track = scrollBar.Track
	track:ClearAllPoints()
	track:SetAllPoints(scrollBar)
	track:DisableDrawLayer("ARTWORK")
	local trackBg = track:CreateTexture(nil, "BACKGROUND")
	trackBg:SetWidth(2)
	trackBg:SetPoint("TOPRIGHT")
	trackBg:SetPoint("BOTTOMRIGHT")
	trackBg:SetColorTexture(DB.r, DB.g, DB.b, .1)

	local thumb = scrollBar:GetThumb()
	thumb:SetWidth(8)
	thumb:SetHitRectInsets(0, 0, 0, 0)
	thumb:DisableDrawLayer("ARTWORK")
	local thumbTex = thumb:CreateTexture(nil, "OVERLAY")
	thumbTex:SetWidth(2)
	thumbTex:SetPoint("TOPRIGHT")
	thumbTex:SetPoint("BOTTOMRIGHT")
	thumbTex:SetColorTexture(DB.r, DB.g, DB.b, .4)
	local highlight = thumb:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints(thumbTex)
	highlight:SetColorTexture(DB.r, DB.g, DB.b, .2)

	-- 原生范围可能大于布局高度，只使用分类实际占用的高度。
	scroll.GetVerticalScrollRange = function()
		return math.max(0, child:GetHeight() - scroll:GetHeight())
	end
	ScrollUtil.InitScrollFrameWithScrollBar(scroll, scrollBar)
	local onRangeChanged = scroll:GetScript("OnScrollRangeChanged")
	scroll:SetScript("OnScrollRangeChanged", function(self, horizontalRange)
		onRangeChanged(self, horizontalRange, self:GetVerticalScrollRange())
	end)
	scroll:SetPanExtent(40)
	scrollBar:SetScript("OnMouseWheel", scroll:GetScript("OnMouseWheel"))
	scrollBar:SetHideIfUnscrollable(true)

	categoryScroll[bagType] = { scroll = scroll, child = child }
	return scroll, child
end

-- 竖直堆叠分类 section，并更新滚动范围
local function UpdateCategoryLayout(parent, bags, bagType)
	local scrollInfo = categoryScroll[bagType]
	if not scrollInfo then return end
	local child = scrollInfo.child
	local scroll = scrollInfo.scroll

	local columns = module:GetContainerColumns(bagType)
	local iconWidth = C.db["Bags"]["IconSize"]
	local spacing = 3
	local scrollWidth = columns * (iconWidth + spacing) - spacing + 10

	child:SetWidth(scrollWidth)
	scroll:SetWidth(scrollWidth)

	local yOffset = 0

	for i = #bags, 1, -1 do
		local container = bags[i]
		if HasContainerItems(container) and CheckForBagReagent(container.name) then
			container:Show()
			container:ClearAllPoints()
			container:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -yOffset)

			yOffset = yOffset + container:GetHeight()
		else
			container:Hide()
		end
	end

	local maxHeight = C.db["Bags"]["ScrollHeight"] or 400
	maxHeight = math.min(maxHeight, UIParent:GetHeight() - 48)
	yOffset = math.max(1, yOffset)
	child:SetHeight(yOffset)
	scroll:SetHeight(math.min(maxHeight, yOffset))
	parent:SetSize(scrollWidth, scroll:GetHeight() + 38)
end

local function highlightFunction(button, match)
	button.searchOverlay:SetShown(not match)
end

local function IsItemMatched(str, text)
	if not str or str == "" then return end
	return strmatch(strlower(str), text)
end

local BagSmartFilter = {
	default = function(item, text)
		text = strlower(text)
		if text == "boe" then
			return item.bindOn == "equip"
		else
			return IsItemMatched(item.subType, text) or IsItemMatched(item.equipLoc, text) or IsItemMatched(item.name, text) or IsItemMatched((item.expacID or 0) + 1, text)
		end
	end,
	_default = "default",
}

function module:CreateInfoFrame()
	local infoFrame = CreateFrame("Button", nil, self)
	infoFrame:SetPoint("TOPLEFT", 10, 0)
	infoFrame:SetSize(140, 32)
	local icon = infoFrame:CreateTexture(nil, "ARTWORK")
	icon:SetAtlas("talents-search-match")
	icon:SetSize(52, 52)
	icon:SetPoint("LEFT", -15, 0)
	icon:SetVertexColor(DB.r, DB.g, DB.b)
	local hl = infoFrame:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAtlas("talents-search-match")
	hl:SetSize(52, 52)
	hl:SetPoint("LEFT", -15, 0)

	local search = self:SpawnPlugin("SearchBar", infoFrame)
	search.highlightFunction = highlightFunction
	search.isGlobal = true
	search:SetPoint("LEFT", 0, 5)
	search:DisableDrawLayer("BACKGROUND")
	local bg = B.CreateBDFrame(search, 0, true)
	bg:SetPoint("TOPLEFT", -5, -5)
	bg:SetPoint("BOTTOMRIGHT", 5, 5)
	search.textFilters = BagSmartFilter

	infoFrame.title = SEARCH
	B.AddTooltip(infoFrame, "ANCHOR_BOTTOMLEFT", DB.InfoColor..L["BagSearchTip"])
end

local function ToggleWidgetButtons(self)
	C.db["Bags"]["HideWidgets"] = not C.db["Bags"]["HideWidgets"]

	local buttons = self.__owner.widgetButtons

	for index, button in pairs(buttons) do
		if index > 2 then
			button:SetShown(not C.db["Bags"]["HideWidgets"])
		end
	end

	if C.db["Bags"]["HideWidgets"] then
		self:SetPoint("RIGHT", buttons[2], "LEFT", -1, 0)
		B.SetupArrow(self.__texture, "left")
		self.tag:Show()
	else
		self:SetPoint("RIGHT", buttons[#buttons], "LEFT", -1, 0)
		B.SetupArrow(self.__texture, "right")
		self.tag:Hide()
	end
	self:Show()
end

function module:CreateCollapseArrow()
	local bu = CreateFrame("Button", nil, self)
	bu:SetSize(20, 20)
	local tex = bu:CreateTexture()
	tex:SetAllPoints()
	B.SetupArrow(tex, "right")
	bu.__texture = tex
	bu:SetScript("OnEnter", B.Texture_OnEnter)
	bu:SetScript("OnLeave", B.Texture_OnLeave)

	local tag = self:SpawnPlugin("TagDisplay", "[money]", self)
	tag:SetFont(unpack(DB.Font))
	tag:SetPoint("RIGHT", bu, "LEFT", -12, 0)
	bu.tag = tag

	bu.__owner = self
	C.db["Bags"]["HideWidgets"] = not C.db["Bags"]["HideWidgets"] -- reset before toggle
	ToggleWidgetButtons(bu)
	bu:SetScript("OnClick", ToggleWidgetButtons)

	self.widgetArrow = bu
end

local function updateBagBar(bar)
	local spacing = 3
	local offset = 5
	local width, height = bar:LayoutButtons("grid", bar.columns, spacing, offset, -offset)
	bar:SetSize(width + offset*2, height + offset*2)
end

function module:CreateBagBar(settings, columns)
	local bagBar = self:SpawnPlugin("BagBar", settings.Bags)
	bagBar:SetPoint("TOPLEFT", self, "TOPRIGHT", 5, 0)
	B.SetBD(bagBar)
	bagBar.highlightFunction = highlightFunction
	bagBar.isGlobal = true
	bagBar:Hide()
	bagBar.columns = columns
	bagBar.UpdateAnchor = updateBagBar
	bagBar:UpdateAnchor()

	self.BagBar = bagBar
end

function module:CreateBagTab(settings, columns, account)
	local bagTab = self:SpawnPlugin("BagTab", settings.Bags)
	bagTab:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -5)
	B.SetBD(bagTab)
	bagTab.highlightFunction = highlightFunction
	bagTab.isGlobal = true
	bagTab:Hide()
	bagTab.columns = columns
	bagTab.UpdateAnchor = updateBagBar
	bagTab:UpdateAnchor()

	local purchaseButton = CreateFrame("Button", "NDui_"..account.."PurchaseButton", bagTab, "InsecureActionButtonTemplate")
	purchaseButton:SetSize(120, 22)
	purchaseButton:SetPoint("TOP", bagTab, "BOTTOM", 0, -5)
	B.CreateFS(purchaseButton, 14, PURCHASE, "info")
	B.Reskin(purchaseButton)
	purchaseButton:Hide()

	purchaseButton:RegisterForClicks("AnyUp", "AnyDown")
	purchaseButton:SetAttribute("type", "click")
	purchaseButton:SetAttribute("clickbutton", module:GetPurchaseButton())
	bagTab.purchaseButton = purchaseButton

	self.BagBar = bagTab
end

local function CloseOrRestoreBags(self, btn)
	if btn == "RightButton" then
		local bag = self.__owner.main
		local bank = self.__owner.bank
		local account = self.__owner.accountbank
		C.db["TempAnchor"][bag:GetName()] = nil
		C.db["TempAnchor"][bank:GetName()] = nil
		C.db["TempAnchor"][account:GetName()] = nil
		bag:ClearAllPoints()
		bag:SetPoint(unpack(bag.__anchor))
		bank:ClearAllPoints()
		bank:SetPoint(unpack(bank.__anchor))
		account:ClearAllPoints()
		account:SetPoint(unpack(bank.__anchor))
		PlaySound(SOUNDKIT.IG_MINIMAP_OPEN)
	else
		module:CloseBags()
	end
end

function module:CreateCloseButton(f)
	local bu = B.CreateButton(self, 22, 22, true, "Atlas:common-icon-redx")
	bu:RegisterForClicks("AnyUp")
	bu.__owner = f
	bu:SetScript("OnClick", CloseOrRestoreBags)
	bu.title = CLOSE.."/"..RESET
	B.AddTooltip(bu, "ANCHOR_TOP")

	return bu
end

function module:CreateAccountBankButton()
	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Icons\\Factionchange")
	bu:RegisterForClicks("AnyUp")
	bu:SetScript("OnClick", function()
		if not C_Bank.CanViewBank(ACCOUNT_BANK_TYPE) then return end

		if BankFrame.BankPanel:ShouldShowLockPrompt() then
			UIErrorsFrame:AddMessage(DB.InfoColor..ACCOUNT_BANK_LOCKED_PROMPT)
		else
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			BankFrame.BankPanel:SetBankType(ACCOUNT_BANK_TYPE)
		end
	end)
	bu.title = ACCOUNT_BANK_PANEL_TITLE
	B.AddTooltip(bu, "ANCHOR_TOP")

	return bu
end

function module:CreateAccountMoney()
	local frame = CreateFrame("Button", nil, self)
	frame:SetSize(50, 22)

	local tag = self:SpawnPlugin("TagDisplay", "[accountmoney]", self)
	tag:SetFont(unpack(DB.Font))
	tag:SetPoint("RIGHT", frame, -2, 0)
	frame.tag = tag

	frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	frame:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			StaticPopup_Hide("BANK_MONEY_DEPOSIT")
			if StaticPopup_Visible("BANK_MONEY_WITHDRAW") then
				StaticPopup_Hide("BANK_MONEY_WITHDRAW")
			else
				StaticPopup_Show("BANK_MONEY_WITHDRAW", nil, nil, {bankType = ACCOUNT_BANK_TYPE})
			end
		else
			StaticPopup_Hide("BANK_MONEY_WITHDRAW")
			if StaticPopup_Visible("BANK_MONEY_DEPOSIT") then
				StaticPopup_Hide("BANK_MONEY_DEPOSIT")
			else
				StaticPopup_Show("BANK_MONEY_DEPOSIT", nil, nil, {bankType = ACCOUNT_BANK_TYPE})
			end
		end
	end)
	frame.title = DB.LeftButton..BANK_DEPOSIT_MONEY_BUTTON_LABEL.."|n"..DB.RightButton..BANK_WITHDRAW_MONEY_BUTTON_LABEL
	B.AddTooltip(frame, "ANCHOR_TOP")


	return frame
end

function module:CreateBankButton()
	local bu = B.CreateButton(self, 22, 22, true, "Atlas:Banker")
	bu:SetScript("OnClick", function()
		if not C_Bank.CanViewBank(CHAR_BANK_TYPE) then return end

		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		BankFrame.BankPanel:SetBankType(CHAR_BANK_TYPE)
	end)
	bu.title = BANK
	B.AddTooltip(bu, "ANCHOR_TOP")

	return bu
end

local function updateAccountBankDeposit(bu)
	if GetCVarBool("bankAutoDepositReagents") then
		bu.bg:SetBackdropBorderColor(1, .8, 0)
	else
		B.SetBorderColor(bu.bg)
	end
end

function module:CreateAccountBankDeposit()
	local bu = B.CreateButton(self, 22, 22, true, "Atlas:GreenCross")
	bu.Icon:SetOutside()
	bu:RegisterForClicks("AnyUp")
	bu:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			local isOn = GetCVarBool("bankAutoDepositReagents")
			SetCVar("bankAutoDepositReagents", isOn and 0 or 1)
			updateAccountBankDeposit(bu)
		end
	end)
	bu:SetScript("OnDoubleClick", function(_, btn)
		if btn == "LeftButton" then
			C_Bank.AutoDepositItemsIntoBank(ACCOUNT_BANK_TYPE)
		end
	end)
	bu.title = ACCOUNT_BANK_DEPOSIT_BUTTON_LABEL
	B.AddTooltip(bu, "ANCHOR_TOP", DB.InfoColor..L["AccountDepositTip"])
	updateAccountBankDeposit(bu)

	return bu
end

function module:CreateBankDeposit()
	local bu = B.CreateButton(self, 22, 22, true, "Atlas:GreenCross")
	bu.Icon:SetOutside()
	bu:RegisterForClicks("AnyUp")
	bu:SetScript("OnDoubleClick", function(_, btn)
		if btn == "LeftButton" then
			C_Bank.AutoDepositItemsIntoBank(CHAR_BANK_TYPE)
		end
	end)
	bu.title = CHARACTER_BANK_DEPOSIT_BUTTON_LABEL
	B.AddTooltip(bu, "ANCHOR_TOP", DB.InfoColor..L["BankDepositTip"])

	return bu
end

local function ToggleBackpacks(self)
	local parent = self.__owner
	if not parent.BagBar then return end
	B:TogglePanel(parent.BagBar)
	if parent.BagBar:IsShown() then
		if parent.keyring and parent.keyring:IsShown() then parent.keyToggle:Click() end
		self.bg:SetBackdropBorderColor(1, .8, 0)
		PlaySound(SOUNDKIT.IG_BACKPACK_OPEN)
	else
		B.SetBorderColor(self.bg)
		PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE)
	end
end

function module:CreateKeyToggle()
	local parent = self
	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Icons\\INV_Misc_Key_12")
	bu:SetScript("OnClick", function()
		local keyring = parent.keyring
		keyring:SetShown(not keyring:IsShown())
		if keyring:IsShown() then
			bu.bg:SetBackdropBorderColor(1, .8, 0)
			if parent.BagBar and parent.BagBar:IsShown() then parent.bagToggle:Click() end
		else
			B.SetBorderColor(bu.bg)
		end
	end)
	bu.title = KEYRING
	B.AddTooltip(bu, "ANCHOR_TOP")
	self.keyToggle = bu

	return bu
end

function module:CreateBagToggle(click)
	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Icons\\inv_misc_bag_08")
	bu.__owner = self
	bu:SetScript("OnClick", ToggleBackpacks)
	bu.title = BACKPACK_TOOLTIP
	B.AddTooltip(bu, "ANCHOR_TOP")
	self.bagToggle = bu
	if click then
		ToggleBackpacks(bu)
	end

	return bu
end

function module:CreateSortButton(name)
	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Icons\\INV_Pet_Broom")
	bu:SetScript("OnClick", function()
		if C.db["Bags"]["BagSortMode"] == 3 then
			UIErrorsFrame:AddMessage(DB.InfoColor..L["BagSortDisabled"])
			return
		end

		if name == "Bank" then
			SortBankBags()
		elseif name == "Account" then
			C_Container.SortAccountBankBags()
		else
			if C.db["Bags"]["BagSortMode"] == 1 then
				SortBags()
			elseif C.db["Bags"]["BagSortMode"] == 2 then
				if InCombatLockdown() then
					UIErrorsFrame:AddMessage(DB.InfoColor..ERR_NOT_IN_COMBAT)
				else
					SortBags()
					wipe(sortCache)
					module.Bags.isSorting = true
					C_Timer_After(.5, module.ReverseSort)
				end
			end
		end
	end)
	bu.title = L["Sort"]
	B.AddTooltip(bu, "ANCHOR_TOP")

	return bu
end

function module:GetContainerEmptySlot(bagID)
	for slotID = 1, GetContainerNumSlots(bagID) do
		if not GetContainerItemID(bagID, slotID) then
			return slotID
		end
	end
end

function module:GetEmptySlot(name)
	name = strmatch(name, "^(.-)Other$") or name

	if name == "Bag" then
		for bagID = 0, 4 do
			local slotID = module:GetContainerEmptySlot(bagID)
			if slotID then
				return bagID, slotID
			end
		end
	elseif name == "Bank" then
		for _, bagID in ipairs(cargBags.BagStrings.bank) do
			local slotID = module:GetContainerEmptySlot(bagID)
			if slotID then
				return bagID, slotID
			end
		end
	elseif name == "BagReagent" then
		local slotID = module:GetContainerEmptySlot(5)
		if slotID then
			return 5, slotID
		end
	elseif name == "Account" then
		for _, bagID in ipairs(cargBags.BagStrings.accountbank) do
			local slotID = module:GetContainerEmptySlot(bagID)
			if slotID then
				return bagID, slotID
			end
		end
	end
end

function module:FreeSlotOnDrop()
	local bagID, slotID = module:GetEmptySlot(self.__name)
	if slotID then
		PickupContainerItem(bagID, slotID)
	end
end

local freeSlotContainer = {
	["Bag"] = true,
	["Bank"] = true,
	["Account"] = true,
	["BagOther"] = true,
	["BankOther"] = true,
	["BagReagent"] = true,
	["AccountOther"] = true,
}

function module:CreateFreeSlots()
	local name = self.name
	if not freeSlotContainer[name] then return end
	if compactLayout and self.Settings.Bags then return end

	local slot = CreateFrame("Button", name.."FreeSlot", self, "BackdropTemplate")
	slot:SetSize(self.iconSize, self.iconSize)
	slot:SetHighlightTexture(DB.bdTex)
	slot:GetHighlightTexture():SetVertexColor(1, 1, 1, .25)
	slot:GetHighlightTexture():SetInside()
	B.CreateBD(slot, .3)
	slot:SetBackdropColor(.3, .3, .3, .3)
	slot:SetScript("OnMouseUp", module.FreeSlotOnDrop)
	slot:SetScript("OnReceiveDrag", module.FreeSlotOnDrop)
	B.AddTooltip(slot, "ANCHOR_RIGHT", L["FreeSlots"])
	slot.__name = name

	local tag = self:SpawnPlugin("TagDisplay", "[space]", slot)
	B.SetFontSize(tag, C.db["Bags"]["FontSize"] + 2)
	tag:SetTextColor(.6, .8, 1)
	tag:SetPoint("CENTER", 1, 0)
	tag.__name = name
	slot.tag = tag

	self.freeSlot = slot
end

local toggleButtons = {}
function module:SelectToggleButton(id)
	for index, button in pairs(toggleButtons) do
		if index ~= id then
			button.__turnOff()
		end
	end
end

local splitEnable
local function saveSplitCount(self)
	local count = self:GetText() or ""
	C.db["Bags"]["SplitCount"] = tonumber(count) or 1
end

function module:CreateSplitButton()
	local enabledText = DB.InfoColor..L["SplitMode Enabled"]

	local splitFrame = CreateFrame("Frame", nil, self)
	splitFrame:SetSize(100, 50)
	splitFrame:SetPoint("TOPRIGHT", self, "TOPLEFT", -5, 0)
	B.CreateFS(splitFrame, 14, L["SplitCount"], "system", "TOP", 1, -5)
	B.SetBD(splitFrame)
	splitFrame:Hide()
	local editbox = B.CreateEditBox(splitFrame, 90, 20)
	editbox:SetPoint("BOTTOMLEFT", 5, 5)
	editbox:SetJustifyH("CENTER")
	editbox:SetScript("OnTextChanged", saveSplitCount)

	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Icons\\Ability_Monk_CounteractMagic")
	bu.__turnOff = function()
		B.SetBorderColor(bu.bg)
		bu.text = nil
		splitFrame:Hide()
		splitEnable = nil
	end
	bu:SetScript("OnClick", function(self)
		module:SelectToggleButton(1)
		splitEnable = not splitEnable
		if splitEnable then
			self.bg:SetBackdropBorderColor(1, .8, 0)
			self.text = enabledText
			splitFrame:Show()
			editbox:SetText(C.db["Bags"]["SplitCount"])
		else
			self.__turnOff()
		end
		self:GetScript("OnEnter")(self)
	end)
	bu:SetScript("OnHide", bu.__turnOff)
	bu.title = L["QuickSplit"]
	B.AddTooltip(bu, "ANCHOR_TOP")

	toggleButtons[1] = bu

	return bu
end

local function splitOnClick(self)
	if not splitEnable then return end

	PickupContainerItem(self.bagId, self.slotId)

	local info = C_Container.GetContainerItemInfo(self.bagId, self.slotId)
	local texture = info and info.iconFileID
	local itemCount = info and info.stackCount
	local locked = info and info.isLocked

	if texture and not locked and itemCount and itemCount > C.db["Bags"]["SplitCount"] then
		SplitContainerItem(self.bagId, self.slotId, C.db["Bags"]["SplitCount"])

		local bagID, slotID = module:GetEmptySlot("Bag")
		if slotID then
			PickupContainerItem(bagID, slotID)
		end
	end
end

local favouriteEnable

local function GetCustomGroupTitle(index)
	return C.db["Bags"]["CustomNames"][index] or (PREFERENCES.." "..index)
end

StaticPopupDialogs["NDUI_RENAMECUSTOMGROUP"] = {
	text = BATTLE_PET_RENAME,
	button1 = OKAY,
	button2 = CANCEL,
	OnAccept = function(self)
		local index = module.selectGroupIndex
		local text = self.EditBox:GetText()
		C.db["Bags"]["CustomNames"][index] = text ~= "" and text or nil

		local title = GetCustomGroupTitle(index)
		module.CustomMenu[index+2].text = title
		for _, bagType in ipairs({"Bag", "Bank", "Account"}) do
			module.Bags:GetContainer(bagType.."Custom"..index).header.title:SetText(title)
		end
	end,
	EditBoxOnEscapePressed = function(self)
		self:GetParent():Hide()
	end,
	whileDead = 1,
	showAlert = 1,
	hasEditBox = 1,
	editBoxWidth = 250,
}

function module:RenameCustomGroup(index)
	module.selectGroupIndex = index
	StaticPopup_Show("NDUI_RENAMECUSTOMGROUP")
end

function module:MoveItemToCustomBag(index)
	local itemID = module.selectItemID
	if index == 0 then
		if C.db["Bags"]["CustomItems"][itemID] then
			C.db["Bags"]["CustomItems"][itemID] = nil
		end
	else
		C.db["Bags"]["CustomItems"][itemID] = index
	end
	module:UpdateAllBags()
end

function module:IsItemInCustomBag()
	local index = self.arg1
	local itemID = module.selectItemID
	return (index == 0 and not C.db["Bags"]["CustomItems"][itemID]) or (C.db["Bags"]["CustomItems"][itemID] == index)
end

function module:CreateFavouriteButton()
	local menuList = {
		{text = "", icon = 134400, isTitle = true, notCheckable = true, tCoordLeft = .08, tCoordRight = .92, tCoordTop = .08, tCoordBottom = .92},
		{text = NONE, arg1 = 0, func = module.MoveItemToCustomBag, checked = module.IsItemInCustomBag},
	}
	for i = 1, 5 do
		tinsert(menuList, {
			text = GetCustomGroupTitle(i), arg1 = i, func = module.MoveItemToCustomBag, checked = module.IsItemInCustomBag, hasArrow = true,
			menuList = {{text = BATTLE_PET_RENAME, arg1 = i, func = module.RenameCustomGroup}}
		})
	end
	module.CustomMenu = menuList

	local enabledText = DB.InfoColor..L["FavouriteMode Enabled"]

	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Icons\\PetBattle_Health")
	bu.__turnOff = function()
		B.SetBorderColor(bu.bg)
		bu.text = nil
		favouriteEnable = nil
	end
	bu:SetScript("OnClick", function(self)
		module:SelectToggleButton(2)
		favouriteEnable = not favouriteEnable
		if favouriteEnable then
			self.bg:SetBackdropBorderColor(1, .8, 0)
			self.text = enabledText
		else
			self.__turnOff()
		end
		self:GetScript("OnEnter")(self)
	end)
	bu:SetScript("OnHide", bu.__turnOff)
	bu.title = L["FavouriteMode"]
	B.AddTooltip(bu, "ANCHOR_TOP")

	toggleButtons[2] = bu

	return bu
end

local function favouriteOnClick(self)
	if not favouriteEnable then return end

	local info = C_Container.GetContainerItemInfo(self.bagId, self.slotId)
	local texture = info and info.iconFileID
	local quality = info and info.quality
	local link = info and info.hyperlink
	local itemID = info and info.itemID

	if texture and quality > Enum.ItemQuality.Poor then
		ClearCursor()
		module.selectItemID = itemID
		module.CustomMenu[1].text = link
		module.CustomMenu[1].icon = texture
		EasyMenu(module.CustomMenu, B.EasyMenu, self, 0, 0, "MENU")
	end
end

StaticPopupDialogs["NDUI_WIPE_JUNK_LIST"] = {
	text = L["Reset junklist warning"],
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		wipe(NDuiADB["CustomJunkList"])
	end,
	whileDead = 1,
}
local customJunkEnable
function module:CreateJunkButton()
	local enabledText = DB.InfoColor..L["JunkMode Enabled"]

	local bu = B.CreateButton(self, 22, 22, true, "Interface\\BUTTONS\\UI-GroupLoot-Coin-Up")
	bu.Icon:SetPoint("TOPLEFT", C.mult, -3)
	bu.Icon:SetPoint("BOTTOMRIGHT", -C.mult, -3)
	bu.__turnOff = function()
		B.SetBorderColor(bu.bg)
		bu.text = nil
		customJunkEnable = nil
	end
	bu:SetScript("OnClick", function(self)
		if IsAltKeyDown() and IsControlKeyDown() then
			StaticPopup_Show("NDUI_WIPE_JUNK_LIST")
			return
		end

		module:SelectToggleButton(3)
		customJunkEnable = not customJunkEnable
		if customJunkEnable then
			self.bg:SetBackdropBorderColor(1, .8, 0)
			self.text = enabledText
		else
			bu.__turnOff()
		end
		module:UpdateAllBags()
		self:GetScript("OnEnter")(self)
	end)
	bu:SetScript("OnHide", bu.__turnOff)
	bu.title = L["CustomJunkMode"]
	B.AddTooltip(bu, "ANCHOR_TOP")

	toggleButtons[3] = bu

	return bu
end

local function customJunkOnClick(self)
	if not customJunkEnable then return end

	local info = C_Container.GetContainerItemInfo(self.bagId, self.slotId)
	local texture = info and info.iconFileID
	local itemID = info and info.itemID

	local price = select(11, C_Item.GetItemInfo(itemID))
	if texture and price > 0 then
		if NDuiADB["CustomJunkList"][itemID] then
			NDuiADB["CustomJunkList"][itemID] = nil
		else
			NDuiADB["CustomJunkList"][itemID] = true
		end
		ClearCursor()
		module:UpdateAllBags()
	end
end

local deleteEnable
function module:CreateDeleteButton()
	local enabledText = DB.InfoColor..L["DeleteMode Enabled"]

	local bu = B.CreateButton(self, 22, 22, true, "Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	bu.Icon:SetPoint("TOPLEFT", 3, -2)
	bu.Icon:SetPoint("BOTTOMRIGHT", -1, 2)
	bu.__turnOff = function()
		B.SetBorderColor(bu.bg)
		bu.text = nil
		deleteEnable = nil
	end
	bu:SetScript("OnClick", function(self)
		module:SelectToggleButton(4)
		deleteEnable = not deleteEnable
		if deleteEnable then
			self.bg:SetBackdropBorderColor(1, .8, 0)
			self.text = enabledText
		else
			bu.__turnOff()
		end
		self:GetScript("OnEnter")(self)
	end)
	bu:SetScript("OnHide", bu.__turnOff)
	bu.title = L["ItemDeleteMode"]
	B.AddTooltip(bu, "ANCHOR_TOP")

	toggleButtons[4] = bu

	return bu
end

local function deleteButtonOnClick(self)
	if not deleteEnable then return end

	local info = C_Container.GetContainerItemInfo(self.bagId, self.slotId)
	local texture = info and info.iconFileID
	local quality = info and info.quality

	if IsControlKeyDown() and IsAltKeyDown() and texture and (quality < Enum.ItemQuality.Rare or quality == Enum.ItemQuality.Heirloom) then
		PickupContainerItem(self.bagId, self.slotId)
		DeleteCursorItem()
	end
end

function module:ButtonOnClick(btn)
	if btn ~= "LeftButton" then return end
	splitOnClick(self)
	favouriteOnClick(self)
	customJunkOnClick(self)
	deleteButtonOnClick(self)
end

function module:UpdateAllBags()
	if self.Bags and self.Bags:IsShown() then
		self.Bags:BAG_UPDATE()
	end
end

function module:OpenBags()
	cargBags:SetBagsShown(true)
end

function module:CloseBags()
	cargBags:SetBagsShown(false)
end

function module:GetPurchaseButton()
	-- Use the addon-safe BankPanelPurchaseButtonScriptTemplate (reads overrideBankType),
	-- not the Camelot BankPanel.PurchaseButton which reads the tainted active bank type
	local panel = _G.BankPanel
	local prompt = panel and panel.PurchasePrompt
	local cost = prompt and prompt.TabCostFrame
	return cost and cost.PurchaseButton
end

function module:OnLogin()
	if not C.db["Bags"]["Enable"] then return end
	compactLayout = C.db["Bags"]["LayoutMode"] == true

	-- Settings
	local iconSize = C.db["Bags"]["IconSize"]
	local showNewItem = C.db["Bags"]["ShowNewItem"]
	local hasCanIMogIt = IsAddOnLoaded("CanIMogIt")
	local hasPawn = IsAddOnLoaded("Pawn")

	-- Init
	local Backpack = cargBags:NewImplementation("NDui_Backpack")
	Backpack:RegisterBlizzard()
	Backpack:HookScript("OnShow", function() PlaySound(SOUNDKIT.IG_BACKPACK_OPEN) end)
	Backpack:HookScript("OnHide", function() PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE) end)

	module.Bags = Backpack
	module.BagsType = {}
	module.BagsType[0] = 0	-- backpack

	local f = {}
	local filters = module:GetFilters()
	local MyContainer = Backpack:GetContainerClass()
	module.ContainerGroups = {["Bag"] = {}, ["Bank"] = {}, ["Account"] = {}}

	local function AddNewContainer(bagType, index, name, filter)
		if not compactLayout then index = index - 1 end
		local newContainer = MyContainer:New(name, {BagType = bagType, Index = index})
		newContainer:SetFilter(filter, true)
		module.ContainerGroups[bagType][index] = newContainer
	end

	function Backpack:OnInit()
		for i = 1, 5 do
			AddNewContainer("Bag", i+1, "BagCustom"..i, filters["bagCustom"..i])
		end
		AddNewContainer("Bag", 22, "AmmoItem", filters.bagAmmo)
		AddNewContainer("Bag", 7, "BagReagent", filters.onlyBagReagent)
		AddNewContainer("Bag", 21, "Junk", filters.bagsJunk)
		AddNewContainer("Bag", 10, "EquipSet", filters.bagEquipSet)
		AddNewContainer("Bag", 11, "BagBOE", filters.bagBOE)
		AddNewContainer("Bag", 8, "AzeriteItem", filters.bagAzeriteItem)
		AddNewContainer("Bag", 19, "BagLegacy", filters.bagLegacy)
		AddNewContainer("Bag", 20, "BagLower", filters.bagLower)
		AddNewContainer("Bag", 9, "Equipment", filters.bagEquipment)
		AddNewContainer("Bag", 12, "BagCollection", filters.bagCollection)
		AddNewContainer("Bag", 16, "BagStone", filters.bagStone)
		AddNewContainer("Bag", 17, "Consumable", filters.bagConsumable)
		AddNewContainer("Bag", 14, "BagGoods", filters.bagGoods)
		AddNewContainer("Bag", 18, "BagQuest", filters.bagQuest)
		AddNewContainer("Bag", 15, "BagAnima", filters.bagAnima)
		AddNewContainer("Bag", 13, "BagDecor", filters.bagDecor)
		if compactLayout then AddNewContainer("Bag", 1, "BagOther", filters.onlyBags) end

		f.main = MyContainer:New("Bag", {Bags = "bags", BagType = "Bag"})
		f.main.__anchor = {"BOTTOMRIGHT", -50, 50}
		f.main:SetPoint(unpack(f.main.__anchor))
		f.main:SetFilter(compactLayout and function() end or filters.onlyBags, true)

		local keyring = MyContainer:New("Keyring", {Bags = "keyring", BagType = "Bag", Parent = f.main})
		keyring:SetFilter(filters.onlyKeyring, true)
		keyring:SetPoint("TOPRIGHT", f.main, "BOTTOMRIGHT", 0, -5)
		keyring:Hide()
		f.main.keyring = keyring

		for i = 1, 5 do
			AddNewContainer("Bank", i+1, "BankCustom"..i, filters["bankCustom"..i])
		end
		AddNewContainer("Bank", 20, "BankAmmoItem", filters.bankAmmo)
		AddNewContainer("Bank", 9, "BankEquipSet", filters.bankEquipSet)
		AddNewContainer("Bank", 10, "BankBOE", filters.bankBOE)
		AddNewContainer("Bank", 7, "BankAzeriteItem", filters.bankAzeriteItem)
		AddNewContainer("Bank", 11, "BankLegendary", filters.bankLegendary)
		AddNewContainer("Bank", 18, "BankLegacy", filters.bankLegacy)
		AddNewContainer("Bank", 19, "BankLower", filters.bankLower)
		AddNewContainer("Bank", 8, "BankEquipment", filters.bankEquipment)
		AddNewContainer("Bank", 12, "BankCollection", filters.bankCollection)
		AddNewContainer("Bank", 16, "BankConsumable", filters.bankConsumable)
		AddNewContainer("Bank", 14, "BankGoods", filters.bankGoods)
		AddNewContainer("Bank", 17, "BankQuest", filters.bankQuest)
		AddNewContainer("Bank", 15, "BankAnima", filters.bankAnima)
		AddNewContainer("Bank", 13, "BankDecor", filters.bankDecor)
		if compactLayout then AddNewContainer("Bank", 1, "BankOther", filters.onlyBank) end

		f.bank = MyContainer:New("Bank", {Bags = "bank", BagType = "Bank"})
		f.bank.__anchor = {"BOTTOMLEFT", 50, 50}
		f.bank:SetPoint(unpack(f.bank.__anchor))
		f.bank:SetFilter(compactLayout and function() end or filters.onlyBank, true)
		f.bank:Hide()

		for i = 1, 5 do
			AddNewContainer("Account", i+1, "AccountCustom"..i, filters["accountCustom"..i])
		end
		AddNewContainer("Account", 9, "AccountBOE", filters.accountBOE)
		AddNewContainer("Account", 8, "AccountLegacy", filters.accountLegacy)
		AddNewContainer("Account", 7, "AccountEquipment", filters.accountEquipment)
		AddNewContainer("Account", 11, "AccountConsumable", filters.accountConsumable)
		AddNewContainer("Account", 10, "AccountGoods", filters.accountGoods)
		if compactLayout then AddNewContainer("Account", 1, "AccountOther", filters.accountbank) end

		f.accountbank = MyContainer:New("Account", {Bags = "accountbank", BagType = "Account"})
		f.accountbank:SetFilter(compactLayout and function() end or filters.accountbank, true)
		f.accountbank:SetPoint(unpack(f.bank.__anchor))
		f.accountbank:Hide()

		if compactLayout then
			for _, bagType in ipairs({"Bag", "Bank", "Account"}) do
				module:CreateCategoryScroll(Backpack.contByName[bagType], bagType)
			end
		end

		for bagType, groups in pairs(module.ContainerGroups) do
			for _, container in ipairs(groups) do
				local scrollInfo = GetCategoryScroll(bagType)
				local parent = Backpack.contByName[bagType]
				container:SetParent(scrollInfo and scrollInfo.child or parent)
				if not compactLayout then B.CreateMF(container, parent, true) end
			end
		end
	end

	BankFrame:SetParent(B.HiddenFrame)

	-- The hidden parent prevents Blizzard's visibility scripts from running.
	local initBagType
	function Backpack:OnBankOpened()
		-- Camelot's SetTab reads GetActiveBankType() while refreshing the bag buttons.
		BankFrame.BankPanel:Show()
		local tabID = C_Bank.CanViewBank(CHAR_BANK_TYPE) and BankFrame.characterBankTabID or BankFrame.accountBankTabID
		BankFrame:SetTab(tabID)
		BankFrame.BankPanel:OnShow()

		if not initBagType then
			module:UpdateBagSize()
			initBagType = true
		end
	end

	function Backpack:OnBankClosed()
		BankFrame.BankPanel:Hide()
		BankFrame.BankPanel:OnHide()
		self:GetContainer("Bank"):Hide()
		self:GetContainer("Account"):Hide()

		local purchaseButton = module:GetPurchaseButton()
		if purchaseButton then
			purchaseButton:SetAttribute("overrideBankType", nil)
		end
	end

	local MyButton = Backpack:GetItemButtonClass()
	MyButton:Scaffold("Default")
	module:SetupItemContext(MyButton)

	function MyButton:OnCreate()
		self:SetNormalTexture(0)
		self:SetPushedTexture(0)
		self:SetHighlightTexture(DB.bdTex)
		self:GetHighlightTexture():SetVertexColor(1, 1, 1, .25)
		self:GetHighlightTexture():SetInside()
		self:SetSize(iconSize, iconSize)

		self.Icon:SetInside()
		self.Icon:SetTexCoord(unpack(DB.TexCoord))
		self.Count:SetPoint("BOTTOMRIGHT", -1, 2)
		B.SetFontSize(self.Count, C.db["Bags"]["FontSize"])
		self.Cooldown:SetInside()
		self.IconOverlay:SetInside()
		self.IconOverlay2:SetInside()

		B.CreateBD(self, .3)
		self:SetBackdropColor(.3, .3, .3, .3)

		local parentFrame = CreateFrame("Frame", nil, self)
		parentFrame:SetAllPoints()
		parentFrame:SetFrameLevel(5)

		self.Favourite = parentFrame:CreateTexture(nil, "ARTWORK")
		self.Favourite:SetAtlas("collections-icon-favorites")
		self.Favourite:SetSize(30, 30)
		self.Favourite:SetPoint("TOPLEFT", -12, 9)

		self.QuestTag = B.CreateFS(self, 30, "!", "system", "LEFT", 3, 0)
		self.iLvl = B.CreateFS(self, C.db["Bags"]["FontSize"], "", false, "BOTTOMLEFT", 1, 2)

		if showNewItem then
			self.glowFrame = B.CreateGlowFrame(self, iconSize)
		end

		self:HookScript("OnClick", module.ButtonOnClick)

		if hasCanIMogIt then
			self.canIMogIt = parentFrame:CreateTexture(nil, "OVERLAY")
			self.canIMogIt:SetSize(13, 13)
			self.canIMogIt:SetPoint(unpack(CanIMogIt.ICON_LOCATIONS[CanIMogItOptions["iconLocation"]]))
		end

		if not self.ProfessionQualityOverlay then
			self.ProfessionQualityOverlay = self:CreateTexture(nil, "OVERLAY")
			self.ProfessionQualityOverlay:SetPoint("TOPLEFT", -3, 2)
		end

		module:SetupItemContextButton(self)
	end

	function MyButton:ItemOnEnter()
		if self.glowFrame then
			B.HideOverlayGlow(self.glowFrame)
			C_NewItems_RemoveNewItem(self.bagId, self.slotId)
		end
	end

	local bagTypeColor = {
		[-1] = {.67, .83, .45, .25},-- 箭袋/弹药
		[0] = {.3, .3, .3, .3},		-- 容器
		[1] = false,				-- 灵魂袋
		[2] = {0, .5, 0, .25},		-- 草药袋
		[3] = {.8, 0, .8, .25},		-- 附魔袋
		[4] = {1, .8, 0, .25},		-- 工程袋
		[5] = {0, .8, .8, .25},		-- 宝石袋
		[6] = {.5, .4, 0, .25},		-- 矿石袋
		[7] = {.8, .5, .5, .25},	-- 制皮包
		[8] = {.8, .8, .8, .25},	-- 铭文包
		[9] = {.4, .6, 1, .25},		-- 工具箱
		[10] = {.8, 0, 0, .25},		-- 烹饪包
		[11] = {.2, .8, .2, .25},	-- 材料包
	}

	local function isItemNeedsLevel(item)
		return item.link and item.quality > 1 and item.ilvl
	end

	local function GetIconOverlayAtlas(item)
		if not item.link then return end

		if C_AzeriteEmpoweredItem_IsAzeriteEmpoweredItemByID(item.link) then
			return "AzeriteIconFrame"
		elseif C_Item.IsCosmeticItem(item.link) then
			return "CosmeticIconFrame"
		elseif C_Soulbinds_IsItemConduitByItemInfo(item.link) then
			return "ConduitIconFrame", "ConduitIconFrame-Corners"
		end
	end

	local function UpdateCanIMogIt(self, item)
		if not self.canIMogIt then return end

		local text, unmodifiedText = CanIMogIt:GetTooltipText(nil, item.bagId, item.slotId)
		if text and text ~= "" then
			local icon = CanIMogIt.tooltipOverlayIcons[unmodifiedText]
			self.canIMogIt:SetTexture(icon)
			self.canIMogIt:Show()
		else
			self.canIMogIt:Hide()
		end
	end

	local function UpdatePawnArrow(self, item)
		if not hasPawn then return end
		if not PawnIsContainerItemAnUpgrade then return end
		if self.UpgradeIcon then
			self.UpgradeIcon:SetShown(PawnIsContainerItemAnUpgrade(item.bagId, item.slotId))
		end
	end

	function MyButton:OnUpdateButton(item)
		if self.JunkIcon then
			if (MerchantFrame:IsShown() or customJunkEnable) and (item.quality == Enum.ItemQuality.Poor or NDuiADB["CustomJunkList"][item.id]) and item.hasPrice then
				self.JunkIcon:Show()
			else
				self.JunkIcon:Hide()
			end
		end

		self.IconOverlay:SetVertexColor(1, 1, 1)
		self.IconOverlay:Hide()
		self.IconOverlay2:Hide()
		local atlas, secondAtlas = GetIconOverlayAtlas(item)
		if atlas then
			self.IconOverlay:SetAtlas(atlas)
			self.IconOverlay:Show()
			if secondAtlas then
				local color = DB.QualityColors[item.quality or 1]
				self.IconOverlay:SetVertexColor(color.r, color.g, color.b)
				self.IconOverlay2:SetAtlas(secondAtlas)
				self.IconOverlay2:Show()
			end
		end

		if self.ProfessionQualityOverlay then
			self.ProfessionQualityOverlay:SetAtlas(nil)
			SetItemCraftingQualityOverlay(self, item.link)
		end

		if C.db["Bags"]["CustomItems"][item.id] and not C.db["Bags"]["ItemFilter"] then
			self.Favourite:Show()
		else
			self.Favourite:Hide()
		end

		self.iLvl:SetText("")
		if C.db["Bags"]["BagsiLvl"] then
			local level = item.level -- ilvl for keystone and battlepet
			if not level and isItemNeedsLevel(item) then
				level = item.ilvl
			end
			if level then
				local color = DB.QualityColors[item.quality]
				self.iLvl:SetText(level)
				self.iLvl:SetTextColor(color.r, color.g, color.b)
			end
		end

		if self.glowFrame then
			if C_NewItems_IsNewItem(item.bagId, item.slotId) then
				B.ShowOverlayGlow(self.glowFrame)
			else
				B.HideOverlayGlow(self.glowFrame)
			end
		end

		if C.db["Bags"]["SpecialBagsColor"] then
			local bagType = module.BagsType[item.bagId]
			local color = bagTypeColor[bagType] or bagTypeColor[0]
			self:SetBackdropColor(unpack(color))
		else
			self:SetBackdropColor(.3, .3, .3, .3)
		end

		-- Hide empty tooltip
		if not item.texture and GameTooltip:GetOwner() == self then
			GameTooltip:Hide()
		end

		-- Support CanIMogIt
		UpdateCanIMogIt(self, item)

		-- Support Pawn
		UpdatePawnArrow(self, item)
	end

	function MyButton:OnUpdateQuest(item)
		if item.questID and not item.questActive then
			self.QuestTag:Show()
		else
			self.QuestTag:Hide()
		end

		if item.questID or item.isQuestItem then
			self:SetBackdropBorderColor(.8, .8, 0)
		elseif item.quality and item.quality > -1 then
			local color = DB.QualityColors[item.quality]
			self:SetBackdropBorderColor(color.r, color.g, color.b)
		else
			self:SetBackdropBorderColor(0, 0, 0)
		end
	end

	local function UpdateContainerLayout(bagType)
		local parent = Backpack.contByName[bagType]
		if not parent then return end
		local groups = module.ContainerGroups[bagType]
		if compactLayout then
			UpdateCategoryLayout(parent, groups, bagType)
		else
			UpdateClassicLayout(parent, groups, bagType)
		end
	end

	local pendingLayouts, layoutScheduled = {}, false
	function module:ScheduleLayout(bagType)
		pendingLayouts[bagType] = true
		if layoutScheduled then return end
		layoutScheduled = true
		C_Timer_After(0, function()
			layoutScheduled = false
			for pendingType in pairs(pendingLayouts) do
				pendingLayouts[pendingType] = nil
				UpdateContainerLayout(pendingType)
			end
		end)
	end

	function module:UpdateAllAnchors()
		for _, bagType in ipairs({"Bag", "Bank", "Account"}) do
			pendingLayouts[bagType] = nil
			UpdateContainerLayout(bagType)
		end
	end

	function module:UpdateScrollHeight()
		if not compactLayout then return end
		for _, bagType in ipairs({"Bag", "Bank", "Account"}) do
			module:ScheduleLayout(bagType)
		end
	end

	function module:GetContainerColumns(bagType)
		if bagType == "Bag" then
			return C.db["Bags"]["BagsWidth"]
		elseif bagType == "Bank" then
			return C.db["Bags"]["BankWidth"]
		elseif bagType == "Account" then
			return C.db["Bags"]["AccountWidth"]
		end
	end

	function MyContainer:OnContentsChanged(gridOnly)
		if compactLayout and self.Settings.Bags then
			if not gridOnly then module:ScheduleLayout(self.Settings.BagType) end
			return
		end
		self:SortButtons("bagSlot")

		local columns = module:GetContainerColumns(self.Settings.BagType)
		local offset = 38
		local spacing = 3
		local xOffset = 5
		local yOffset = -offset + xOffset
		local _, height = self:LayoutButtons("grid", columns, spacing, xOffset, yOffset)
		local width = columns * (iconSize+spacing)-spacing

		if self.freeSlot then
			if C.db["Bags"]["GatherEmpty"] then
				local numSlots = #self.buttons + 1
				local row = ceil(numSlots / columns)
				local col = numSlots % columns
				if col == 0 then col = columns end
				local xPos = (col-1) * (iconSize + spacing)
				local yPos = -1 * (row-1) * (iconSize + spacing)

				self.freeSlot:ClearAllPoints()
				self.freeSlot:SetPoint("TOPLEFT", self, "TOPLEFT", xPos+xOffset, yPos+yOffset)
				self.freeSlot:Show()

				if height < 0 then
					height = iconSize
				elseif col == 1 then
					height = height + iconSize + spacing
				end
			else
				self.freeSlot:Hide()
			end
		end
		self:SetSize(width + xOffset*2, height + offset)

		if not gridOnly then
			module:ScheduleLayout(self.Settings.BagType)
		end
	end

	function MyContainer:OnCreate(name, settings)
		self.Settings = settings
		self:SetFrameStrata("HIGH")
		-- 滚动子容器不能独立限制屏幕位置，否则会抵消滚动偏移。
		self:SetClampedToScreen(not compactLayout or settings.Bags ~= nil)
		if not compactLayout or settings.Bags then
			local bg = B.SetBD(self)
			if compactLayout then
				-- 主容器保留整体边界，背景只覆盖顶部工具栏。
				bg:SetPoint("BOTTOMRIGHT", self, "TOPRIGHT", C.mult, -33-C.mult)
			end
		end
		if settings.Bags then
			B.CreateMF(self, nil, true)
		end

		self.iconSize = iconSize
		module.CreateFreeSlots(self)

		local label
		if name == "Keyring" then
			label = KEYRING
		elseif strmatch(name, "AmmoItem$") then
			label = DB.MyClass == "HUNTER" and INVTYPE_AMMO or SOUL_SHARDS
		elseif strmatch(name, "AzeriteItem$") then
			label = L["Azerite Armor"]
		elseif strmatch(name, "Equipment$") then
			label = BAG_FILTER_EQUIPMENT
		elseif strmatch(name, "EquipSet$") then
			label = L["Equipement Set"]
		elseif name == "BankLegendary" then
			label = LOOT_JOURNAL_LEGENDARIES
		elseif strmatch(name, "Consumable$") then
			label = BAG_FILTER_CONSUMABLES
		elseif name == "Junk" then
			label = BAG_FILTER_JUNK
		elseif strmatch(name, "Collection") then
			label = COLLECTIONS
		elseif strmatch(name, "Goods") then
			label = AUCTION_CATEGORY_TRADE_GOODS
		elseif strmatch(name, "Quest") then
			label = QUESTS_LABEL
		elseif strmatch(name, "Anima") then
			label = POWER_TYPE_ANIMA
		elseif strmatch(name, "Custom%d") then
			label = GetCustomGroupTitle(tonumber(strmatch(name, "Custom(%d+)$")))
		elseif name == "BagReagent" then
			label = L["ReagentBag"]
		elseif strmatch(name, "Other$") then
			label = OTHER
		elseif name == "BagStone" then
			label = C_Spell.GetSpellName(404861)
		elseif strmatch(name, "BOE") then
			label = ITEM_BIND_ON_EQUIP
		elseif strmatch(name, "Lower") then
			label = L["LowerItem"]
		elseif strmatch(name, "Legacy") then
			label = L["LegacyItem"]
		elseif strmatch(name, "Decor") then
			label = AUCTION_CATEGORY_HOUSING
		end
		if label then
			module:CreateCategoryHeader(self, label)
			return
		end

		module.CreateInfoFrame(self)

		local buttons = {}
		buttons[1] = module.CreateCloseButton(self, f)
		buttons[2] = module.CreateSortButton(self, name)
		if name == "Bag" then
			module.CreateBagBar(self, settings, 1)
			buttons[3] = module.CreateKeyToggle(self)
			buttons[4] = module.CreateBagToggle(self)
			buttons[5] = module.CreateSplitButton(self)
			buttons[6] = module.CreateFavouriteButton(self)
			buttons[7] = module.CreateJunkButton(self)
			buttons[8] = module.CreateDeleteButton(self)
		elseif name == "Bank" then
			module.CreateBagTab(self, settings, 6, "Bank")
			buttons[3] = module.CreateBagToggle(self)
			buttons[4] = module.CreateBankDeposit(self)
			buttons[5] = module.CreateAccountBankButton(self)
		elseif name == "Account" then
			module.CreateBagTab(self, settings, 5, "Account")
			buttons[3] = module.CreateBagToggle(self)
			buttons[4] = module.CreateAccountBankDeposit(self)
			buttons[5] = module.CreateBankButton(self)
			buttons[6] = module.CreateAccountMoney(self)
		end

		for i = 1, #buttons do
			local bu = buttons[i]
			if not bu then break end
			if i == 1 then
				bu:SetPoint("TOPRIGHT", -5, -5)
			else
				bu:SetPoint("RIGHT", buttons[i-1], "LEFT", -3, 0)
			end
		end
		self.widgetButtons = buttons

		if name == "Bag" then module.CreateCollapseArrow(self) end

		self:HookScript("OnShow", B.RestoreMF)
	end

	local function updateBagSize(button)
		button:SetSize(iconSize, iconSize)
		if button.glowFrame then
			button.glowFrame:SetSize(iconSize+8, iconSize+8)
		end
		B.SetFontSize(button.Count, C.db["Bags"]["FontSize"])
		B.SetFontSize(button.iLvl, C.db["Bags"]["FontSize"])
	end

	function module:UpdateBagSize()
		iconSize = C.db["Bags"]["IconSize"]
		for _, container in pairs(Backpack.contByName) do
			container:ApplyToButtons(updateBagSize)
			if container.freeSlot then
				container.freeSlot:SetSize(iconSize, iconSize)
				B.SetFontSize(container.freeSlot.tag, C.db["Bags"]["FontSize"]+2)
			end
			if container.BagBar then
				for _, bagButton in pairs(container.BagBar.buttons) do
					bagButton:SetSize(iconSize, iconSize)
				end
				container.BagBar:UpdateAnchor()
			end
			container:OnContentsChanged(true)
		end

		module:UpdateAllAnchors()
	end

	local BagButton = Backpack:GetClass("BagButton", true, "BagButton")
	function BagButton:OnCreate()
		self:SetNormalTexture(0)
		self:SetPushedTexture(0)
		self:SetHighlightTexture(DB.bdTex)
		self:GetHighlightTexture():SetVertexColor(1, 1, 1, .25)
		self:GetHighlightTexture():SetInside()

		self:SetSize(iconSize, iconSize)
		B.CreateBD(self, .25)
		self.Icon:SetInside()
		self.Icon:SetTexCoord(unpack(DB.TexCoord))
	end

	function BagButton:OnUpdateButton()
		self:SetBackdropBorderColor(0, 0, 0)

		local id = GetInventoryItemID("player", (self.GetInventorySlot and self:GetInventorySlot()) or self.invID)
		if not id then return end
		local _, _, quality, _, _, _, _, _, _, _, _, classID, subClassID = C_Item.GetItemInfo(id)
		if not quality or quality == 1 then quality = 0 end
		local color = DB.QualityColors[quality]
		if not self.hidden and not self.notBought then
			self:SetBackdropBorderColor(color.r, color.g, color.b)
		end

		if classID == Enum.ItemClass.Container then
			module.BagsType[self.bagId] = subClassID or 0
		elseif classID == Enum.ItemClass.Quiver then
			module.BagsType[self.bagId] = -1
		else
			module.BagsType[self.bagId] = 0
		end
	end

	-- Sort order
	C_Container.SetSortBagsRightToLeft(C.db["Bags"]["BagSortMode"] == 1)
	C_Container.SetInsertItemsLeftToRight(false)

	-- Init
	C.db["Bags"]["GatherEmpty"] = not C.db["Bags"]["GatherEmpty"]
	Backpack:Toggle()
	C.db["Bags"]["GatherEmpty"] = not C.db["Bags"]["GatherEmpty"]
	Backpack:Toggle()
	module.initComplete = true

	B:RegisterEvent("TRADE_SHOW", module.OpenBags)
	B:RegisterEvent("TRADE_CLOSED", module.CloseBags)

	-- Update infobar slots
	local INFO = B:GetModule("Infobar")
	if INFO and INFO.modules then
		for _, info in pairs(INFO.modules) do
			if info.name == "Gold" then
				Backpack.OnOpen = function()
					if not NDuiADB["ShowSlots"] then return end
					info:onEvent()
				end
				break
			end
		end
	end

	-- Fixes
	local passedSystems = {
		["TutorialReagentBag"] = true,
	}
	hooksecurefunc(HelpTip, "Show", function(self, _, info)
		if info and passedSystems[info.system] then
			self:HideAllSystem(info.system)
		end
	end)
	SetCVarBitfield("closedInfoFrames", LE_FRAME_TUTORIAL_EQUIP_REAGENT_BAG, true)

	SetCVar("professionToolSlotsExampleShown", 1)
	SetCVar("professionAccessorySlotsExampleShown", 1)

	-- BankFrame:SetTab auto-buys the free first tab via protected C_Bank.PurchaseBankTab,
	-- which is forbidden when selecting the tab from addon code; use the purchase button instead
	BankFrame.PurchaseFirstSlot = B.Dummy

	-- Bank frame paging
	hooksecurefunc(BankFrame.BankPanel, "SetBankType", function(self, bankType)
		local bank = module.Bags:GetContainer("Bank")
		if bank then
			bank:SetShown(bankType == CHAR_BANK_TYPE)
			bank.BagBar.purchaseButton:SetShown(C_Bank.CanPurchaseBankTab(bankType))
		end
		local account = module.Bags:GetContainer("Account")
		if account then
			account:SetShown(bankType == ACCOUNT_BANK_TYPE)
			account.BagBar.purchaseButton:SetShown(C_Bank.CanPurchaseBankTab(bankType))
		end
		local purchaseButton = module:GetPurchaseButton()
		if purchaseButton then
			purchaseButton:SetAttribute("overrideBankType", bankType)
		end
		module:UpdateAllBags()
	end)

	-- Delay updates for data jam
	local updater = CreateFrame("Frame", nil, f.main)
	updater:Hide()
	updater:SetScript("OnUpdate", function(self, elapsed)
		self.delay = self.delay - elapsed
		if self.delay < 0 then
			module:UpdateAllBags()
			self:Hide()
		end
	end)

	B:RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
		if module.Bags and module.Bags:IsShown() then
			updater.delay = 1
			updater:Show()
		end
	end)
end
