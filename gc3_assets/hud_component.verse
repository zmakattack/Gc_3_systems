using { /Fortnite.com/UI }
using { /Fortnite.com/Playspaces }
using { /Verse.org/SceneGraph }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Simulation }

(Agent : agent).GetHUD<public>() : ?hud_component =
    if (Player := player[Agent]):
        TempAgent := Player.GetSimulatingAgent()
        if (TempAgent.GetParent[]):
            Print("TempAgent has parent")
        else:
            Print("TempAgent has no parent")
        if (Comp := TempAgent.GetComponent[hud_component]):
            return option{Comp}
        else:
            Comp := hud_component{Entity:=TempAgent}
            TempAgent.AddComponents(array{Comp})
            return option{Comp}

    else:

        false
hud_component<public>:= class<final_super>(component):
    OnEndSimulation<override>() : void =
        RemoveAllCanvas()
    HideFNHUD<public>() : void =
        HideHUDElements(array{creative_hud_identifier_all{}})
    ShowFNHUD<public>() : void =
        ShowHUDElements(array{creative_hud_identifier_all{}})
    ShowHUDElements<public>( HUDElements:[]hud_element_identifier) : void =
        if:
            Playspace := Entity.GetPlayspaceForEntity[]
            Player := player[Entity.FindAgent[]]
        then:
            HUDController := Playspace.GetHUDController()
            HUDController.ShowElementsForPlayer(Player,HUDElements)
            
    HideHUDElements<public>( HUDElements:[]hud_element_identifier) : void =
        if:
            Playspace := Entity.GetPlayspaceForEntity[]
            
        then:
            HUDController := Playspace.GetHUDController()
            if:
                Player := player[Entity.FindAgent[]]
            then:
                HUDController.HideElementsForPlayer(Player,HUDElements)
            else:
                HUDController.HideElements(HUDElements)
        else:
            
    HideShield<public>() : void =
        HideHUDElements(array:
            creative_hud_identifier_shields{},
            creative_hud_identifier_shield_numbers{}
        )

    ShowShield<public>() : void =
        ShowHUDElements(array:
            creative_hud_identifier_shields{},
            creative_hud_identifier_shield_numbers{}
        )
    HideHealthAndShield<public>() : void =
        HideShield()
        HideHUDElements(array:
            creative_hud_identifier_health{},
            creative_hud_identifier_health_numbers{}
        )
    
    ShowHealthAndShield<public>() : void =
        ShowShield()
        ShowHUDElements(array:
            creative_hud_identifier_health{},
            creative_hud_identifier_health_numbers{}
        )
    
    ResetHUDElements<public>( HUDElements:[]hud_element_identifier) : void =
        if:
            Playspace := Entity.GetPlayspaceForEntity[]
            Player := player[Entity.FindAgent[]]
        then:
            HUDController := Playspace.GetHUDController()
            HUDController.ResetElementsForPlayer(Player,HUDElements)

    AddedCanvasEvent<public>: event(tuple(widget,string)) = event(tuple(widget,string)){} #Canvas added, canvas ID
    RemovedCanvasEvent<public>: event(tuple(widget,string)) = event(tuple(widget,string)){} #Canvas added, canvas ID


    var CanvasMap<private> : [string]?widget = map{}

    SetFocus<public>(Widget : widget) : void =
        if (Player:=player[Entity.FindAgent[]], PlayerUI:=GetPlayerUI[Player]):
            PlayerUI.SetFocus(Widget)

    GetCanvas<public>(ID : string)<decides><transacts>: widget =
        CanvasMap[ID]?

    GetWidget<public>(ID : string)<decides><transacts>: widget =
        CanvasMap[ID]?

    CanvasExists<public>(ID : string)<transacts><decides>: widget =
        return CanvasMap[ID]?



    AddCanvas(ID : string,?AllowInput : logic = false): void =
        if (Canvas := CanvasExists[ID]):
            AddCanvas(Canvas,ID,?AllowInput:=AllowInput)
    var InteractiveCanvas : ?string = false

    InMenu()<transacts><decides> : string = InteractiveCanvas?

    AddCanvas<public>(Canvas : widget, ID : string, ?AllowInput : logic = false): void =
        if (Agent := player[Entity.FindAgent[]]):
            if (Old := InteractiveCanvas?,AllowInput?):
                RemoveCanvas(Old)


            RemoveCanvas(ID)
            Agent.ApplyCanvas(Canvas,AllowInput)
            Canvas.SetVisibility(widget_visibility.Visible)
            if:
                set CanvasMap[ID] = option{Canvas}
            if (AllowInput?):
                set InteractiveCanvas = option{ID}
            AddedCanvasEvent.Signal((Canvas,ID))
        
    (Agent : agent).ApplyCanvas<public>(Canvas : widget, AllowInput : logic): void =
        if (Player:=player[Agent], PlayerUI:=GetPlayerUI[Player]):

            if (AllowInput = true):
                PlayerUI.AddWidget(Canvas,player_ui_slot{InputMode:=ui_input_mode.All})
            else:
                PlayerUI.AddWidget(Canvas,player_ui_slot{InputMode:=ui_input_mode.None})
    #------------------------------------------------
    (Agent : agent).RemoveCanvas<public>(Canvas : widget):void=
        if(Player:=player[Agent], PlayerUI:=GetPlayerUI[Player]):
            PlayerUI.RemoveWidget(Canvas)
    #-------------------------------------------------------------------


    RemoveCanvas<public>(ID : string,?DestructiveRemove : logic = true): void =
        if (Canvas := CanvasExists[ID],Agent := player[Entity.FindAgent[]]):
            Agent.RemoveCanvas(Canvas)
            Canvas.SetVisibility(widget_visibility.Hidden)
            RemovedCanvasEvent.Signal((Canvas,ID))
            if (DestructiveRemove?):
                if:
                    set CanvasMap[ID] = false
                if (ID =InteractiveCanvas?):
                    set InteractiveCanvas = false




                    
    AddWidget<public>(InWidget : widget,ID : string, ?AllowInput : logic = false): void =
        if(Player:=player[Entity.FindAgent[]], PlayerUI:=GetPlayerUI[Player]):
            if (Old := InteractiveCanvas?,AllowInput?):
                RemoveWidget(Old)

            
            RemoveWidget(ID)
            PlayerUI.AddWidget(InWidget,player_ui_slot{InputMode:= AllowInput? and ui_input_mode.All or ui_input_mode.None})
            InWidget.SetVisibility(widget_visibility.Visible)
            if:
                set CanvasMap[ID] = option{InWidget}
            if (AllowInput?):
                set InteractiveCanvas = option{ID}
            AddedCanvasEvent.Signal((InWidget,ID))
        



    RemoveWidget<public>(ID : string): void =
        if (Widget := CanvasExists[ID],Player:=player[Entity.FindAgent[]], PlayerUI:=GetPlayerUI[Player]):
            PlayerUI.RemoveWidget(Widget)
            Widget.SetVisibility(widget_visibility.Hidden)
            RemovedCanvasEvent.Signal((Widget,ID))
            if:
                set CanvasMap[ID] = false
            if (ID =InteractiveCanvas?):
                set InteractiveCanvas = false


    RemoveAllCanvas(): void =
        for (ID -> Canvas : CanvasMap):
            RemoveCanvas(ID)

    AddTemporaryWidget<public>(Canvas : widget,ID : string,DisplayTime : float, ?AllowInput : logic = false)<suspends> : void =
        AddWidget(Canvas,ID,?AllowInput:=AllowInput)
        var Completed : logic = false
        race:
            block:
                loop:
                    Result := AddedCanvasEvent.Await()
                    if (Result(1) = ID):
                        break
            block:
                Sleep(DisplayTime)
                RemoveWidget(ID)
        set Completed = true

    AddTemporaryCanvas<public>(Canvas : canvas,ID : string,DisplayTime : float, ?AllowInput : logic = false,?DestructiveRemove : logic = true)<suspends> : void =
        AddCanvas(Canvas,ID,?AllowInput:=AllowInput)
        var Completed : logic = false
<#         defer:
            ##Defer removing {ID}",?Color:=NamedColors.Red)
            RemoveCanvas(ID,?DestructiveRemove:=DestructiveRemove) #>
        race:
            block:
                loop:
                    Result := AddedCanvasEvent.Await()
                    if (Result(1) = ID):
                        break
            block:
                Sleep(DisplayTime)
                RemoveCanvas(ID,?DestructiveRemove:=DestructiveRemove)
        set Completed = true
        


