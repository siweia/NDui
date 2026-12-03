local _, ns = ...
local B, C, L, DB = unpack(ns)

tinsert(C.defaultThemes, function()
	if not C.db["Skins"]["BlizzardSkins"] then return end

	TaxiFrame:DisableDrawLayer("BORDER")
	TaxiFrame:DisableDrawLayer("OVERLAY")
	B.StripTextures(TaxiFrame.NineSlice)

	B.SetBD(TaxiFrame, nil, 3, -23, -5, 3)
	B.ReskinClose(TaxiFrame.CloseButton, TaxiRouteMap)
end)