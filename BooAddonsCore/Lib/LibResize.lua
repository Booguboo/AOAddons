--------------------------------------------------------------------------------
-- LibResizer.lua
-- Resizer Library by hal.dll, version 2014-05-09
-- Based on LibDnD.lua "Drag&Drop Library" by SLA, version 2011-05-28
-- Allods Online 3.0+ only supported
-- Help and Updates: 
--------------------------------------------------------------------------------
Global( "Resizer", {} )
-- PUBLIC FUNCTIONS
function Resizer.Init( ID, wtResizable, wtReacting, fUseCfg, fLockedToScreenArea, Limits, HighPos, FadeLevelUnfocused, Callback, CallbackArg, fCallbackLazy )
	if not ID then return end
	if not wtResizable then return end
	wtReacting = wtReacting or Resizer.GetResizer(wtResizable)
	if not wtReacting then return end
	Resizer.Widgets[ ID ] = {}
	Resizer.Widgets[ ID ].wtResizable = wtResizable
	Resizer.Widgets[ ID ].wtReacting = wtReacting
	Resizer.Widgets[ ID ].Callback = Callback or function() end
	Resizer.Widgets[ ID ].CallbackArg = CallbackArg
	Resizer.Widgets[ ID ].CallbackLazy = fCallbackLazy or false
	Resizer.Widgets[ ID ].Enabled = true
	Resizer.Widgets[ ID ].fUseCfg = fUseCfg or false
	Resizer.Widgets[ ID ].fLockedToScreenArea = fLockedToScreenArea == nil and true or fLockedToScreenArea
	if type( HighPos ) == "table" then
		local Placement = wtReacting:GetPlacementPlain()
		if HighPos[1] then
			Placement.highPosX = HighPos[1]
		end
		if HighPos[2] then
			Placement.highPosY = HighPos[2]
		end
		wtReacting:SetPlacementPlain(Placement)
	end
	if FadeLevelUnfocused then
		if FadeLevelUnfocused < 0.0 then
			FadeLevelUnfocused = 0.0
		elseif FadeLevelUnfocused >= 0.99 then
			FadeLevelUnfocused = nil
		end
	end
	Resizer.Widgets[ ID ].Fade = FadeLevelUnfocused
	if FadeLevelUnfocused then
		wtReacting:SetFade( FadeLevelUnfocused )
	end
	wtReacting:Show(true)
	local Size = wtReacting:GetPlacementPlain()
	Resizer.Widgets[ ID ].Limits = { Size.sizeX, Size.sizeY, -1, -1 } -- { minW, minH, maxW, maxH }
	if type( Limits ) == "table" then
		for i = 1, 4 do
			Resizer.Widgets[ ID ].Limits[ i ] = Max( { Resizer.Widgets[ ID ].Limits[ i ], Limits[ i ], Limits[ i ] and Resizer.Widgets[ ID ].Limits[ i - 2 ] } )
		end -- TODO Sanity checks
	end
	local InitialPlace = wtResizable:GetPlacementPlain()
	if fUseCfg then
		local CfgX = GetConfig( "w" .. ID .. "w" )
		local CfgY = GetConfig( "w" .. ID .. "h" )
		if CfgX and CfgY then
			InitialPlace.sizeX = CfgX
			InitialPlace.sizeY = CfgY
			wtResizable:SetPlacementPlain( Resizer.NormalizePlacement( InitialPlace, ID ) )
			Resizer.Widgets[ ID ].Callback( Resizer.Widgets[ ID ].CallbackArg )
		end
	end
	Resizer.Widgets[ ID ].Initial = { W = InitialPlace.sizeX , H = InitialPlace.sizeY }
	--[[local mt = getmetatable( wtReacting )
	if not mt.__Show then
		mt.__Show = mt.Show
		mt.Show = function ( self, show )
			self:__Show( show )
			Resizer.Register( self, show )
		end
	end]]
	--mt.SetPlacementPlain = function() end
	Resizer.Register( wtReacting, true )
end
-- Ways to provide ResizeCorner widget descriptor:
-- 1. Add ResizeCorner.Default.*.xdb to children of (each of) *.xdb of your
--    resizable widget(s) (if you're satisfied with default parameters and
--    placement)
-- 2. Add your own *.xdb referring to ResizeCorner.Prototype.*.xdb to children
--    of *.xdb of your resizable widget (if you wish to change default
--    parameters and placement for a particular widget)
-- 3. Add ResizeCorner.Default.*.xdb to children of your mainForm (if you
--    are satisfied with default parameters and placement to be used for all
--    resizable widgets which do not have resize corner explicitly specified
--    in children)
-- You can also provide any other widget in wtReacting Resizer.Init parameter
function Resizer.GetResizer( wtResizable )
	if not wtResizable then return end
	local wtResizer = wtResizable:GetChildUnchecked( "ResizeCorner", false )
	if not wtResizer then
		if Resizer.ResizerDesc then
			wtResizer = mainForm:CreateWidgetByDesc( Resizer.ResizerDesc )
			--wtResizer:SetName( "ResizeCorner" )
		else
			-- Do not create new, just reuse existing --
			wtResizer = mainForm:GetChildUnchecked( "ResizeCorner", false )
			if wtResizer then
				Resizer.ResizerDesc = wtResizer:GetWidgetDesc()
			end
		end
		if wtResizer then
			wtResizable:AddChild(wtResizer)
		end
	end
	return wtResizer
end
function Resizer.Enable( wtWidget, fEnable )
	if not Resizer.Widgets then return end
	local ID = Resizer.GetWidgetID( wtWidget )
	if ID and Resizer.Widgets[ ID ].Enabled ~= fEnable then
		Resizer.Widgets[ ID ].Enabled = fEnable
		Resizer.Register( wtWidget, fEnable )
	end
end
function Resizer.IsDragging()
	return Resizer.Dragging and true or false
end
function GetConfig( name )
	local cfg = userMods.GetGlobalConfigSection( common.GetAddonName() )
	if not name then return cfg end
	return cfg and cfg[ name ]
end
function SetConfig( name, value )
	local cfg = userMods.GetGlobalConfigSection( common.GetAddonName() ) or {}
	if type( name ) == "table" then
		for i, v in pairs( name ) do cfg[ i ] = v end
	elseif name ~= nil then
		cfg[ name ] = value
	end
	userMods.SetGlobalConfigSection( common.GetAddonName(), cfg )
end
function Max( args )
	local retval
	for _,v in pairs(args) do
		if retval == nil or retval < v then
			retval = v
		end
	end
	return retval
end
-- INTERNAL FUNCTIONS
function Resizer.AllocateDnDID( wtWidget )
	return wtWidget:GetId() * DND_CONTAINER_STEP + DND_GENERIC_WIDGET_USER
end
--[[
function Resizer.GetDnDId( ItemId )
	return ItemId * DND_CONTAINER_STEP + DND_WIDGET_RESIZE
end]]
function Resizer.GetItemId( DnDId )
	return ( DnDId - DND_GENERIC_WIDGET_USER ) / DND_CONTAINER_STEP
end
function Resizer.GetWidgetID( wtWidget )
	local WtId = wtWidget:GetInstanceId()
	for ID, W in pairs( Resizer.Widgets ) do
		if W.wtReacting:GetInstanceId() == WtId then
			return ID, true
		elseif W.wtResizable:GetInstanceId() == WtId then
			return ID, false
		end
	end
end
function Resizer.Register( wtWidget, fRegister )
	if not Resizer.Widgets then return end
	local ID = Resizer.GetWidgetID( wtWidget )
	if ID then
		local currentDNDState = Resizer.Widgets[ ID ].wtReacting:DNDGetState()
		if fRegister and Resizer.Widgets[ ID ].Enabled and Resizer.Widgets[ ID ].wtReacting:IsVisible() then
			if currentDNDState == DND_STATE_NOT_REGISTERED then
				--mission.DNDRegister( Resizer.Widgets[ ID ].wtReacting, Resizer.GetDnDId( ID ), true )
				Resizer.Widgets[ ID ].wtReacting:DNDRegister(Resizer.AllocateDnDID(Resizer.Widgets[ ID ].wtReacting), true)
			end
		elseif not fRegister then
			if Resizer.Dragging == ID then Resizer.OnDragCancelled() end
			if currentDNDState ~= DND_STATE_NOT_REGISTERED then
				Resizer.Widgets[ ID ].wtReacting:DNDUnregister()
			end
			--mission.DNDUnregister( Resizer.Widgets[ ID ].wtReacting )
		end
	end
end
function Resizer.NormalizePlacement( Place, ID )
	if Place.sizeX < Resizer.Widgets[ ID ].Limits[ 1 ] then
		Place.sizeX = Resizer.Widgets[ ID ].Limits[ 1 ] end
	if Resizer.Widgets[ ID ].Limits[ 3 ] >= 0 and Place.sizeX > Resizer.Widgets[ ID ].Limits[ 3 ] then
		Place.sizeX = Resizer.Widgets[ ID ].Limits[ 3 ] end
	if Place.sizeY < Resizer.Widgets[ ID ].Limits[ 2 ] then
		Place.sizeY = Resizer.Widgets[ ID ].Limits[ 2 ] end
	if Resizer.Widgets[ ID ].Limits[ 4 ] >= 0 and Place.sizeY > Resizer.Widgets[ ID ].Limits[ 4 ] then
		Place.sizeY = Resizer.Widgets[ ID ].Limits[ 4 ] end
	if Resizer.Widgets[ ID ].fLockedToScreenArea then
		if Place.sizeX + Place.posX > Resizer.Screen.fullVirtualSizeX then
			Place.sizeX = math.ceil( Resizer.Screen.fullVirtualSizeX ) - Place.posX end
		if Place.sizeY + Place.posY > Resizer.Screen.fullVirtualSizeY then
			Place.sizeY = math.ceil( Resizer.Screen.fullVirtualSizeY ) - Place.posY end
	end
	return Place
end
function Resizer.OnPickAttempt( params )
	local Picking = Resizer.GetWidgetID( params.srcWidget )
	if Resizer.Widgets[ Picking ] and Resizer.Widgets[ Picking ].Enabled then
		Resizer.Place = Resizer.Widgets[ Picking ].wtResizable:GetPlacementPlain()
		Resizer.Reset = Resizer.Widgets[ Picking ].wtResizable:GetPlacementPlain()
		Resizer.Screen = common.GetPosConverterParams()
		Resizer.Cursor = { X = params.posX , Y = params.posY }
		common.SetCursor( "drag" )
		Resizer.Dragging = Picking
		common.RegisterEventHandler( Resizer.OnDragTo, "EVENT_DND_DRAG_TO" )
		common.RegisterEventHandler( Resizer.OnDropAttempt, "EVENT_DND_DROP_ATTEMPT" )
		common.RegisterEventHandler( Resizer.OnDragCancelled, "EVENT_DND_DRAG_CANCELLED" )
		Resizer.Widgets[ Picking ].wtReacting:DNDConfirmPickAttempt()
		--mission.DNDConfirmPickAttempt()
	end
end
function Resizer.OnDragTo( params )
	if not Resizer.Dragging then return end
	Resizer.Place.sizeX = Resizer.Reset.sizeX + math.ceil( ( params.posX - Resizer.Cursor.X ) * Resizer.Screen.fullVirtualSizeX / Resizer.Screen.realSizeX )
	Resizer.Place.sizeY = Resizer.Reset.sizeY + math.ceil( ( params.posY - Resizer.Cursor.Y ) * Resizer.Screen.fullVirtualSizeY / Resizer.Screen.realSizeY )
	Resizer.Widgets[ Resizer.Dragging ].wtResizable:SetPlacementPlain( Resizer.NormalizePlacement( Resizer.Place, Resizer.Dragging ) )
	if not Resizer.Widgets[ Resizer.Dragging ].CallbackLazy then
		Resizer.Widgets[ Resizer.Dragging ].Callback( Resizer.Widgets[ Resizer.Dragging ].CallbackArg )
	end
	common.SetCursor( "drag" )
end
function Resizer.OnDropAttempt()
	Resizer.StopDragging( true )
end
function Resizer.OnDragCancelled()
	Resizer.StopDragging( false )
end
function Resizer.StopDragging( fSuccess )
	if not Resizer.Dragging then return end
	common.UnRegisterEventHandler( Resizer.OnDragTo, "EVENT_DND_DRAG_TO" )
	common.UnRegisterEventHandler( Resizer.OnDropAttempt, "EVENT_DND_DROP_ATTEMPT" )
	common.UnRegisterEventHandler( Resizer.OnDragCancelled, "EVENT_DND_DRAG_CANCELLED" )
	if fSuccess then
		Resizer.Widgets[ Resizer.Dragging ].wtReacting:DNDConfirmDropAttempt()
		--mission.DNDConfirmDropAttempt()
		if Resizer.Widgets[ Resizer.Dragging ].fUseCfg then
			SetConfig( { [ "w"..Resizer.Dragging.."w" ] = Resizer.Place.sizeX, [ "w"..Resizer.Dragging.."h" ] = Resizer.Place.sizeY } )
		end
		Resizer.Widgets[ Resizer.Dragging ].Initial.W = Resizer.Place.sizeX
		Resizer.Widgets[ Resizer.Dragging ].Initial.H = Resizer.Place.sizeY
		if Resizer.Widgets[ Resizer.Dragging ].CallbackLazy then
			Resizer.Widgets[ Resizer.Dragging ].Callback( Resizer.Widgets[ Resizer.Dragging ].CallbackArg )
		end
	else
		Resizer.Widgets[ Resizer.Dragging ].wtResizable:SetPlacementPlain( Resizer.Reset )
		if not Resizer.Widgets[ Resizer.Dragging ].CallbackLazy then
			Resizer.Widgets[ Resizer.Dragging ].Callback( Resizer.Widgets[ Resizer.Dragging ].CallbackArg )
		end
	end
	Resizer.Place = nil
	Resizer.Reset = nil
	Resizer.Cursor = nil
	Resizer.Dragging = nil
	common.SetCursor( "default" )
end
function Resizer.OnResolutionChanged()
	Resizer.OnDragCancelled()
	Resizer.Screen = common.GetPosConverterParams()
	for ID, W in pairs( Resizer.Widgets ) do
		if W.fLockedToScreenArea then
			local InitialPlace = W.wtResizable:GetPlacementPlain()
			InitialPlace.sizeX = W.Initial.W
			InitialPlace.sizeY = W.Initial.H
			W.wtResizable:SetPlacementPlain( Resizer.NormalizePlacement( InitialPlace, ID ) )
			W.Callback( W.CallbackArg )
		end
	end
end
function Resizer.OnMouseFocus( params )
	if Resizer.Dragging then return end
	local ID, fResizer = Resizer.GetWidgetID( params.widget )
	if not ID then return end
	if not Resizer.Widgets[ ID ].Fade then return end
	if fResizer and Resizer.Widgets[ ID ].FadeOnResizable then return end
	if not fResizer then
		Resizer.Widgets[ ID ].FadeOnResizable = true
	end
	if params.active then
		Resizer.Widgets[ ID ].wtReacting:PlayFadeEffect( Resizer.Widgets[ ID ].Fade, 1.0, 200, EA_MONOTONOUS_INCREASE )
	else
		Resizer.Widgets[ ID ].wtReacting:PlayFadeEffect( 1.0, Resizer.Widgets[ ID ].Fade, 200, EA_MONOTONOUS_INCREASE )
	end
end
function Resizer.ModuleInit()
	Resizer.Widgets = {}
	Resizer.Screen = common.GetPosConverterParams()
	common.RegisterEventHandler( Resizer.OnPickAttempt, "EVENT_DND_PICK_ATTEMPT" )
	common.RegisterEventHandler( Resizer.OnResolutionChanged, "EVENT_POS_CONVERTER_CHANGED" )
	common.RegisterReactionHandler( Resizer.OnMouseFocus, "ResizeCornerPointing" )
	Resizer.ModuleInit = nil
end
Resizer.ModuleInit()
