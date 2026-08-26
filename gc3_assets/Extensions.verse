basics<public>:= module:
    using { /Verse.org/SpatialMath }
    using { /Verse.org/Simulation }
    using { /Verse.org/Colors }
    ErrorRed<public> : color = NamedColors.Red
    WarningYellow<public> : color = NamedColors.Yellow
    OneVector<public>: vector3 = vector3{Forward:=1.0,Left:=1.0,Up:=1.0}
    MinusOneVector<public>: vector3 = vector3{Forward:=-1.0,Left:=-1.0,Up:=-1.0}
    TPS<internal> : int = 30
    GetTickLength<public>() : float = 1.0/(TPS*1.0)
    EmptyMessage<localizes><public>: message = "ZN/A"
    StM<localizes><public>(String : string) : message = "{String}"
    operator'+'<public><localizes>(Lhs:message, Rhs:message):message = "{Lhs}{Rhs}"
    GetAgentName<public><localizes>(A : agent) : message = "{A}"



    
participatable<public> := module:
    using { /Verse.org/SceneGraph }
    using { /Verse.org/Simulation }
    participating_player_component<public>:= class<final_super>(component):
        var ParticipatingIn<public>: []participatable_component = array{}
        GetParticipatingIn<public>()<transacts>: []participatable_component = ParticipatingIn

        OnRemovingFromScene<override>(): void =
            Print("--------------------------------------------------------------------Entity removed from parent, leaving participatables",?Color:=basics.WarningYellow,?Duration:=10.0)
            for (Obj : ParticipatingIn):
                Obj.Leave(Entity)
    


    participatable_component<public>:= class<final_super><abstract>(component):
        @editable MaxParticipants : ?int = false
        var EventsInited : logic = false
        var JoinedEvent :  event(entity)  = event(entity){}
        var LeftEvent : event(entity) = event(entity){}
        JoinedAwait<public>()<suspends>: entity =
            if (not EventsInited?):
                set EventsInited = true
                set JoinedEvent = event(entity){}
                set LeftEvent = event(entity){}
            JoinedEvent.Await()
        
        LeftAwait<public>()<suspends>: entity =
            if (not EventsInited?):
                set EventsInited = true
                set JoinedEvent = event(entity){}
                set LeftEvent = event(entity){}
            LeftEvent.Await()



        var<private>EntitiesParticipating<public>: []entity = array{}

        Join<public>(Players : []entity) : void =
            for (Player : Players):
                Join(Player)

        CanJoin<public>(InEntity : entity)<transacts><decides> : void =
            MaxPlayers := MaxParticipants? or 99999
            EntitiesParticipating.Length < MaxPlayers
        CanLeave<public>(InEntity : entity)<transacts><decides> : void = {}

        Join<public>(InPlayer : entity) : void =
            
            if (not EntitiesParticipating.Find[InPlayer] and CanJoin[InPlayer]):
                SimulatingPlayer := InPlayer.FindSimulatingEntity()
                ParticipatingComponent := if (C :=SimulatingPlayer.GetComponent[participating_player_component]){C}else{
                    C := participating_player_component{Entity := SimulatingPlayer}
                    SimulatingPlayer.AddComponents(array{C})
                    C
                }
                set ParticipatingComponent.ParticipatingIn += array{Self}
                if (not EventsInited?):
                    set EventsInited = true
                    set JoinedEvent = event(entity){}
                    set LeftEvent = event(entity){}#GetEntitiesParticipating()
                set EntitiesParticipating = EntitiesParticipating + array{InPlayer}
                JoinedEvent.Signal(InPlayer)
                Joined(InPlayer)


        Leave<public>(InPlayer : entity) : void =
            if (EntitiesParticipating.Find[InPlayer]):
                SimulatingPlayer := InPlayer.FindSimulatingEntity()
                ParticipatingComponent := if (C :=SimulatingPlayer.GetComponent[participating_player_component]){C}else{
                    C := participating_player_component{Entity := SimulatingPlayer}
                    SimulatingPlayer.AddComponents(array{C})
                    C
                }
                if (not CanLeave[InPlayer]):
                    if (ParticipatingComponent.IsSimulating[]):  
                        Print("YOU NO LEAVE")
                        return
                    else:
                        Print("Was unable to respect not letting the player leave")
                set ParticipatingComponent.ParticipatingIn = ParticipatingComponent.ParticipatingIn.RemoveAllElements(Self)
                if (not EventsInited?):
                    set EventsInited = true
                    set JoinedEvent = event(entity){}
                    set LeftEvent = event(entity){}
                set EntitiesParticipating = EntitiesParticipating.RemoveAllElements(InPlayer)
                LeftEvent.Signal(InPlayer)
                Left(InPlayer)

        Joined<public>(InEntity : entity) : void
        Left<public>(InEntity : entity) : void

    helper_participatable_components<public>:= module:
        AFK_zone_component := class(participatable_component):
            @editable Accolade : accolades_device = accolades_device{}
            @editable GrantPer : float = 1.0
            Joined<override>(InEntity : entity) : void =
                if (EntitiesParticipating[0] and not EntitiesParticipating[1]):
                    spawn:
                        TrackAFK()


            TrackAFK()<suspends> : void =
                race:
                    loop:
                        LeftEvent.Await()
                        if (not EntitiesParticipating[0]):
                            break
                    loop:
                        Sleep(GrantPer)
                        for (LEntity : EntitiesParticipating,Agent := LEntity.FindAgent[]):
                            Accolade.Award(Agent)

            Left<override>(InEntity : entity) : void = {}

        display_participants_component<public> :=class<final_super>(component):
            @editable References : []player_reference_device = array{}
            OnSimulate<override>()<suspends>:void =
                if (Participatable := Entity.GetComponent[participatable_component]):
                    race:
                        loop:
                            LEntity := Participatable.JoinedAwait()
                            if (Agent := LEntity.FindAgent[]):
                                Index := Participatable.EntitiesParticipating.Length
                                if (Ref := References[Index-1]):
                                    Ref.Register(Agent)
                        loop:
                            LEntity := Participatable.LeftAwait()
                            if (Agent := LEntity.FindAgent[]):
                                Index := Participatable.EntitiesParticipating.Length
                                if (Ref := References[Index]):
                                    Ref.Clear()

        using { session_module }
        join_participatable_on_join_component<public> :=class<final_super>(component):
            @editable NPCsJoin : logic = false
            OnSimulate<override>()<suspends>:void =
                if (Participatable := Entity.GetComponent[participatable_component]):
                    for (Player : Entity.GetPlayers(),player[Player] or NPCsJoin?):
                        Participatable.Join(Player)
                    loop:
                        Player := Entity.AwaitAgentJoin()
                        if (player[Player] or NPCsJoin?):
                            Participatable.Join(Player)

        using { /Fortnite.com/Devices }
        join_participatable_on_enter_zone_component<public> :=class<final_super>(component):
            @editable Zone : volume_device = volume_device{}
            OnSimulate<override>()<suspends>:void =
                if (Participatable := Entity.GetComponent[participatable_component]):
                    loop:
                        Player := Zone.AgentEntersEvent.Await()
                        Participatable.Join(Player)


        leave_participatable_on_exit_zone_component<public> :=class<final_super>(component):
            @editable Zone : volume_device = volume_device{}
            OnSimulate<override>()<suspends>:void =
                if (Participatable := Entity.GetComponent[participatable_component]):
                    loop:
                        Player := Zone.AgentExitsEvent.Await()
                        Participatable.Leave(Player)





numbers_module<public> := module:
    using { /Verse.org/Simulation }
    int_display<public>:= class:
        SetDisplay<public>: type{_(:int):void}
        var CurrentDisplayNumber : int = 0
        SetValue<public>(NewValue : int) : void =
            set Target = NewValue
            spawn:
                Count()
        var Target : int = 0
        var CountRunning : logic = false
        Count()<suspends> : void =
            if (CountRunning?):
                return
            set CountRunning = true
            var IncrementCount : int = 1
            var TickCount : int = 0
            loop:
                Sleep(0.03)
                if (Target = CurrentDisplayNumber):
                    break
                set TickCount += 1
                if (Mod[TickCount,10] = 0):
                    set IncrementCount += Round[(Abs(Target-CurrentDisplayNumber)*1.0)*0.02] or 1
                IsDecreasing := logic {Target < CurrentDisplayNumber}
                if (IsDecreasing?):
                    set CurrentDisplayNumber -= IncrementCount
                    if (CurrentDisplayNumber < Target):
                        set CurrentDisplayNumber = Target
                else:
                    set CurrentDisplayNumber += IncrementCount
                    if (CurrentDisplayNumber > Target):
                        set CurrentDisplayNumber = Target
                SetDisplay(CurrentDisplayNumber)
            set CountRunning = false


    float_display<public>:= class:
        SetDisplay<public>: type{_(:float):void}
        var CurrentDisplayNumber : float = 0.0
        SetValue<public>(NewValue : float) : void =
            set Target = NewValue
            spawn:
                Count()
        var Target : float = 0.0
        var CountRunning : logic = false
        Count()<suspends> : void =
            if (CountRunning?):
                return
            set CountRunning = true
            var IncrementCount : float = 1.0
            var TickCount : int = 0
            loop:
                loop:
                    Sleep(0.03)
                    if (Target = CurrentDisplayNumber):
                        break
                    set TickCount += 1
                    if (Mod[TickCount,10] = 0):
                        set IncrementCount += 1.0
                    IsDecreasing := logic {Target < CurrentDisplayNumber}
                    if (IsDecreasing?):
                        set CurrentDisplayNumber -= IncrementCount
                        if (CurrentDisplayNumber < Target):
                            set CurrentDisplayNumber = Target
                    else:
                        set CurrentDisplayNumber += IncrementCount
                        if (CurrentDisplayNumber > Target):
                            set CurrentDisplayNumber = Target
                    SetDisplay(CurrentDisplayNumber)
            set CountRunning = false



timer_module<public>:= module:
    using { /Verse.org/Simulation }
    using { /Verse.org/SceneGraph }
    using { /Verse.org/Concurrency }
    using { basics }
    SecondsMessage<localizes>(Seconds : message) : message = "{Seconds}s"
    #MinsAndSecondsMessage<localizes>(Mins:int,Seconds : int) : message = "{Mins} : {Seconds}"
    MinsAndSecondsMessage<localizes>(MinsMessage:message,SecondMessage : message) : message = "{MinsMessage} : {SecondMessage}"
    DummyZeroMessage<localizes> : message = "0"
    IntToMessage<localizes>(Value : int) : message = "{Value}"
    ToMessage<public>(Value : int,MinDigits : int) : message =
        Difference := MinDigits-"{Value}".Length
        var ReturnVal : message = IntToMessage(Value)
        if (Difference > 0):
            for (I := 1..Difference):
                set ReturnVal = DummyZeroMessage + ReturnVal

        return ReturnVal
    ToTime<public>(Time : float) : message =
        if (Time < 60.0):
            return SecondsMessage(ToMessage(Ceil[Time] or -1,2))
        else:
            Mins := Floor[Time/60.0] or -1
            Seconds := (Floor[Time] or -1)-(Mins*60)
            return MinsAndSecondsMessage(ToMessage(Mins,2),ToMessage(Seconds,2))
        #basics.EmptyMessage


    timer_state := enum:
        Idle
        Running
        Paused
    timer_class<public>:= class:
        var<private> MaxDuration<public>: float = -1.0
        var<private>TimeRemaining<public> : float = 0.0
        var State : timer_state = timer_state.Idle
        IsTimerRunning<public>()<transacts><decides> : void = State = timer_state.Running
        UpdateRate<public>: float = 0.2



        TimerStartedEvent<public>: event() = event(){}
        TimerEndedEvent<public>: event() = event(){}
        TimerPausedEvent<public>: event() = event(){}
        TimerResumedEvent<public>: event() = event(){}
        TimerTickedEvent<public>: event(float) = event(float){} #Time remaining
        
        AwaitTimerStop<public>()<suspends> : void =
            
            if (IsTimerRunning[]):
                Print("Timer running")
                race:
                    TimerPausedEvent.Await()
                    TimerEndedEvent.Await()
            else:
                Print("Timer not running")
                Sleep(1.0)

        StartTimer<public>(?RestartIfActive : logic = false) : void =
            StartTimer(MaxDuration,?RestartIfActive:=RestartIfActive) #Start timer without specifing duration
        StartTimer<public>(Duration : float,?RestartIfActive : logic = false) : void =
            if (not IsTimerRunning[] or RestartIfActive?):
                if (IsTimerRunning[]):
                    StopTimer()
                set MaxDuration = Duration
                set TimeRemaining = MaxDuration
                TimerStartedEvent.Signal()
                spawn{ControlTimer()}

        SetTotalTime(Duration : float) : float = 
            if (not IsTimerRunning[]):
                set MaxDuration = Duration
            return Duration

        SetRemainingTime<public>(New : float) : void =
            set TimeRemaining = New
        

        PauseTimer<public>() : void =
            set State = timer_state.Idle
            TimerPausedEvent.Signal()

        ResumeTimer<public>() : void =
            if (not IsTimerRunning[]):
                TimerResumedEvent.Signal()
                spawn{ControlTimer()}

        StopTimer<public>() : void =
            set State = timer_state.Idle
            TimerEndedEvent.Signal()
            set TimeRemaining = 0.0


        ControlTimer<public>()<suspends> : void =
            if (State = timer_state.Running){return}
            set State = timer_state.Running
            Print("Timer running with {MaxDuration} seconds")
            TimerStartEpoch := GetSecondsSinceEpoch()
            var LastLoopEpochTime : float = GetSecondsSinceEpoch()
            loop:
                if (State <> timer_state.Running):
                    break
                Sleep(UpdateRate)
                CurrentEpochTime := GetSecondsSinceEpoch()
                Difference := CurrentEpochTime-LastLoopEpochTime
                set LastLoopEpochTime = CurrentEpochTime

                set TimeRemaining = TimeRemaining - Difference
                TimerTickedEvent.Signal(TimeRemaining)
                if (TimeRemaining <= 0.0):
                    StopTimer()
                    break
            



    (Entity : entity).StartTimer<public>(?OverrideTime : ?float = false,?AddComponent : logic = false): ?awaitable() =
        if (Component := Entity.GetComponent[timer_component]):
            Component.StartTimer(?OverrideTime := OverrideTime)
            return option{Component.GetTimerEndedAwait()}

        else if (AddComponent?): #Add the timer_component to the entity if they don't have it
            Component := timer_component{Entity := Entity}
            Entity.AddComponents(array{Component})
            Component.StartTimer(?OverrideTime := OverrideTime)
            return option{Component.GetTimerEndedAwait()}
        return false

    (Entity : entity).EndTimer<public>() : void =
        if (Component := Entity.GetComponent[timer_component]):
            Component.EndTimer()

            
    (Entity : entity).IsTimerRunning<public>()<transacts><decides> : void =
        Component := Entity.GetComponent[timer_component]
        Component.Timer.State = timer_state.Running


    (Entity : entity).GetTimerEndedEvent<public>() : ?event() =
        if (Component := Entity.GetComponent[timer_component]):
            return option:
                Component.Timer.TimerEndedEvent
        return false

    (Entity : entity).AwaitTimerEnd<public>()<suspends>: void =
        if (Timer := Entity.GetComponent[timer_component].Timer):
            Timer.AwaitTimerStop()



    timer_component<public>:= class<final_super>(component):
        Timer<public>: timer_class= timer_class{}
        GetTimerEndedAwait<public>()<transacts>: awaitable() = Timer.TimerEndedEvent
        GetTimerStartedAwait<public>()<transacts>: awaitable() = Timer.TimerStartedEvent
        @editable var Duration<public>: float = 5.0

        SetDuration<public>(New : float) : void =
            set Duration = New
        StartTimer<public>(?OverrideTime : ?float = false) : void =
            Timer.StartTimer(OverrideTime? or Duration)
            spawn:
                AwaitTimerEnd()

        AwaitTimerEnd()<suspends> : void =
            Sleep(0.0)
            if (Timer.IsTimerRunning[]):
                GetTimerEndedAwait().Await()
                Print("Ended await signalled")
            else:
                Print("Ended")
            EndTimer()

        EndTimer<public>() : void =
            Timer.StopTimer()







g3_interface<public>:= interface:

UI_module<public>:= module:
    using { /Fortnite.com/UI }
    using { /Verse.org/Simulation }
    using { /UnrealEngine.com/Temporary/UI }




    UIBinding<public>(t : type) := class:
        Func<public>: ?type{_(:t):void} = false
        Args<public>: t
        CancelEvent<public>: event() =event(){}
        PressEvent<public> : event(t) = event(t){}
        HoverEvent<public> : event(t) = event(t){}
        UnHoverEvent<public> : event(t) = event(t){}
        Debounce<public>: float = 0.1

        Cancel<public>() : void =
            CancelEvent.Signal()
        Bind<public>(Button : text_button_base) : void =
            spawn{AwaitPress(Button)}


        AwaitPress(Button : text_button_base)<suspends>: void =
            race:
                CancelEvent.Await()
                loop:
                    Button.OnClick().Await()
                    PressEvent.Signal(Args)
                    #Func(Args)
                    Sleep(Debounce)


        Bind<public>(Button : button) : void =
            spawn{AwaitPress(Button)}
        AwaitPress(Button : button)<suspends>: void =
            race:
                CancelEvent.Await()
                loop:
                    Button.HighlightEvent().Await()
                    HoverEvent.Signal(Args)
                loop:
                    Button.UnhighlightEvent().Await()
                    UnHoverEvent.Signal(Args)
                loop:
                    Button.OnClick().Await()
                    PressEvent.Signal(Args)
                    #Func(Args)
                    Sleep(Debounce)

    Bstack_box<public> := class:
        StackBox<public>: stack_box
        var<private>Slots<public>: []stack_box_slot = array{}
        Create<public>(InSlots : []stack_box_slot) : stack_box =
            for (Slot : InSlots):
                Add(Slot)
            return StackBox

        Add<public>(Slot : stack_box_slot) : void =
            set Slots = Slots+ array{Slot}
            StackBox.AddWidget(Slot)
        Remove<public>(Slot : stack_box_slot) : void =
            StackBox.RemoveWidget(Slot.Widget)
            set Slots =Slots.RemoveAllElements(Slot)
        Remove<public>(Widget : widget) : void =
            for (Slot : Slots,Slot.Widget = Widget):
                set Slots = Slots.RemoveAllElements(Slot)
                return

                
        Replace<public>(InSlot : stack_box_slot,Index : int) : logic =
            if (SlotFilled := Slots[Index]):
                RemainingSlots := Slots.Length - Index
                var Remaining : []stack_box_slot = array{}
                for (I := 0..RemainingSlots-1,Widget := Slots[Index+I]):
                    if (Index > 0):
                        set Remaining = Remaining + array{Widget}
                    Remove(Widget)
                for (Slot : array{InSlot}+Remaining):
                    Add(Slot)
                return true
            else:
                return false



        Clear<public>() : void =
            for (Slot : Slots):
                Remove(Slot)
            


    GridObject<public> := class:
        Width<public>: int
        VerticalPadding<public> : float = 8.0
        var VerticalStackBox : Bstack_box = Bstack_box{StackBox := stack_box{Orientation := orientation.Vertical}}
        var HorizontalStackBoxes : []Bstack_box = array{}

        
        Create<public>(InitialSlots : []stack_box_slot) : widget =
            for (Slot : InitialSlots):
                Add(Slot)

            VerticalStackBox.Create()

        var OnRow : int = 0
        var OnColumn : int = 0
        Add<public>(Slot : stack_box_slot) : void =
            if (Box := HorizontalStackBoxes[OnRow]):
                Box.Add(Slot)
                set OnColumn += 1
                if (OnColumn >= Width):
                    set OnColumn = 0
                    set OnRow += 1
            else:
                NewBox := Bstack_box{StackBox := stack_box{Orientation := orientation.Horizontal}}
                set HorizontalStackBoxes = HorizontalStackBoxes + array{NewBox}
                set OnColumn = 0
                set OnRow = HorizontalStackBoxes.Length-1
                VerticalStackBox.Add(stack_box_slot{Widget := NewBox.Create(),Padding := margin{Bottom := VerticalPadding},HorizontalAlignment := horizontal_alignment.Left})

                Add(Slot)

        Clear<public>() : void =
            for (SBox : HorizontalStackBoxes):
                for (Slot : SBox.Slots):
                    VerticalStackBox.Remove(Slot)

            for (Slot : VerticalStackBox.Slots):
                VerticalStackBox.Remove(Slot)
            set OnRow = 0
            set OnColumn = 0
            set HorizontalStackBoxes = array{}

        GetSlot<public>(InIndex : int)<transacts><decides>: stack_box_slot = 
            Index := InIndex+1
            Row := Floor[((Index*1.0)-1.0)/(Width*1.0)]
            Column := Mod[Index-1,Width]
            #"Getting row {Row} column {Column}")
            HorizontalStackBoxes[Row].Slots[Column]

        Length<public>()<transacts>: int = (OnRow*Width) + OnColumn

    DynamicGridObject<public> := class(GridObject):
        GetItems<public>: type{_():[]any}
        CreateWidget<public> : type{_(:int):stack_box_slot}
        UpdateWidget<public> : type{_(:int,:widget,:widget_visibility):void}

        Create<override>(InitialSlots : []stack_box_slot) : widget =
            Update()
            (super:)Create(InitialSlots)
        Update<public>() : void =
            Items := GetItems()
            Difference := Items.Length - Length()
            for (I := 0..Difference,I<>0):
                Add(CreateWidget(I-1))
            for (I := 0..Length()-1,Widget := GetSlot[I].Widget):
                UpdateWidget(I,Widget,if (Items[I]){widget_visibility.Visible}else{widget_visibility.Hidden})

session_module<public>:= module:
    using { /Verse.org/Simulation }
    using { /Verse.org/SceneGraph }
    using { /Fortnite.com/Playspaces }
    (Context : entity).GetPlayers<public>()<transacts>: []agent =
        (Context.GetPlayspaceForEntity[].GetPlayers() or array{})

    (Context : entity).AwaitAgentJoin<public>()<suspends> : agent =
        if (Playspace := Context.GetPlayspaceForEntity[]):
            loop:
                Agent : agent = Playspace.ParticipantAddedEvent().Await()
                return Agent
        else:
            return Err("There is no playspace")

    (Context : entity).AwaitAgentLeave<public>()<suspends> : agent =
        if (Playspace := Context.GetPlayspaceForEntity[]):
            loop:
                Agent : agent = Playspace.ParticipantRemovedEvent().Await()
                return Agent
        else:
            return Err("There is no playspace")

            
    (Context : entity).GetTeam(InTeam : team)<transacts>: int =
        Teams := (Context.GetPlayspaceForEntity[].GetTeamCollection().GetTeams() or array{})
        for (i -> Team : Teams,InTeam = Team):
            return i+1 
        return 1
    
    (Context : entity).GetTeam(TeamIndex : int)<transacts><decides>: team =
        Context.GetPlayspaceForEntity[].GetTeamCollection().GetTeams()[TeamIndex-1]
    
    (Context : entity).GetPlayersOnTeam<public>(TeamIndex : int)<transacts> : []agent =
        var Players : []agent = array{}
        if (Team := Context.GetTeam[TeamIndex]):
            for (Agent : Context.GetPlayspaceForEntity[].GetTeamCollection().GetAgents[Team]):
                set Players = Players+array{Agent}
        return Players


    team_component := class<final_super>(component):
        @editable var Team : int = 1
    
        SetTeam<public>(InTeam : int) : void =
            set Team = InTeam
            
    (Entity : entity).GetTeam<public>()<transacts>: int =
        if (TeamComp := Entity.GetComponent[team_component]):
            TeamComp.Team
        else if (Agent := Entity.FindAgent[]):
            Entity.GetTeam(Entity.GetPlayspaceForEntity[].GetTeamCollection().GetTeam[Agent]) or 1
        else:
            1
    
    (Context : entity).SetTeam<public>(Team : int) : void =
        if:
            Agent := Context.FindAgent[]
            Agent.GetPlayspaceForEntity[].GetTeamCollection().AddToTeam[Agent,Agent.GetTeam[Team]]
        then:
        else:
            SimulatingContext := Context.GetSimulatingAgent()
            TeamComp := if (Comp := SimulatingContext.GetComponent[team_component]){
                Comp
            }else{
                Comp := team_component{Entity:=SimulatingContext}
                SimulatingContext.AddComponents(array{Comp})
                Comp
            }
            TeamComp.SetTeam(Team)

using { entity_module }
entity_module<public> := module:
    using { /Verse.org/Assets }
    (InEntity : entity).UnParent<public>() : void =
        InEntity.RemoveFromParent()
    (InEntity : entity).GetName<public>()<transacts> : message = InEntity.GetComponent[description_component].Name or basics.EmptyMessage
    (InEntity : entity).GetIcon<public>()<transacts> : texture = InEntity.GetComponent[icon_component].Icon or None_texture

    using { /Verse.org/Presentation }
    using { /Verse.org/SceneGraph }
    using { /Verse.org/Simulation }
    using { /Verse.org/SpatialMath }

    using { /Verse.org/SceneGraph/CollisionProfiles }

    using { basics }
    (InEntity : entity).GetLevelEntity<public>()<transacts><decides> : entity = InEntity.GetSimulationEntity[].GetEntities()[0]
    (Entity : entity).ConeOverlapHits<public>(Direction : vector3,Angle : float,Length : float,?NoZCheck : logic = false)<transacts>: []overlap_hit =
        Hits := Entity.FindOverlapHits(Entity.GetGlobalTransform(),collision_sphere{Radius:=Length,CollisionProfile := DynamicOverlapAll})
        var Result :[]overlap_hit = array:
        for:
            Hit : Hits
            HitEntity := Hit.GetEntity()
            HitEntity<>Entity
    
        do:
            TargetPos := HitEntity.GetGlobalTransform().Translation
            
            var ToTarget :vector3 = TargetPos - Entity.GetGlobalTransform().Translation
            if (NoZCheck?):
                set ToTarget.Up = 0.0
            DistanceTo := ToTarget.Length()
        
            if(DistanceTo <= Length):
        
                DirToTarget := ToTarget / DistanceTo
        
                DotP := DotProduct(Direction, DirToTarget)
        
                if(DotP >= Cos(DegreesToRadians(Angle))):
                    set Result += array{Hit}
        return Result




    (InHit : overlap_hit).GetEntity<public>()<transacts> : entity = 
        InHit.TargetComponent.Entity

    (InHit : sweep_hit).GetEntity<public>()<transacts> : entity = 
        InHit.TargetComponent.Entity





    (Entity : entity).GetDisplayName<public>() : message =
        if (Component := Entity.GetComponent[description_component]):
            return Component.Name
        if (Player := Entity.FindAgent[]):
            return GetAgentName(Player)

        EmptyMessage


        
    using { session_module  }
    (Entity : entity).SetVisibleToTeams<public>(Teams : []int) : void =
        var VisibleTo : []player = array{}
        for (Team : Teams):
            for (P : Entity.GetPlayersOnTeam(Team)):
                if (Player := player[P]):
                    set VisibleTo = VisibleTo + array{Player}
        Entity.SetPresentableToPlayers(option{VisibleTo})
    (Entity : entity).SetVisibleToTeam<public>(Team : int) : void =
        Entity.SetVisibleToTeams(array{Team})


    operator'+'<public>(E:entity, C:component):entity={E.AddComponents(array{C}); return E}
    operator'+'<public>(E:entity, Cs:[]component):entity={E.AddComponents(Cs); return E}
    operator'+'<public>(Parent:entity, Child:entity):entity={Parent.AddEntities(array{Child}); return Parent}
    operator'-'<public>(E:entity, C:component):entity={C.RemoveFromEntity(); return E}


    delayed_dispose_comp := class<final_super>(component):
        CancelDelayedDispose<public>: event() = event(){}
        PrematureDispose<public>: event() = event(){}
        OnEndSimulation<override>() : void =
            PrematureDispose.Signal()
    (Entity : entity).DelayedDispose<public>(Duration : float)<suspends> : void =
        Comp := delayed_dispose_comp{Entity:=Entity}
        Entity+Comp
        defer:
            Comp.RemoveFromEntity()
        race:
            Comp.PrematureDispose.Await()
            block{Comp.CancelDelayedDispose.Await(); return}
            Sleep(Duration)

        if (Entity.GetParent[]):
            Entity.UnParent()




RNG_module<public> := module:
    custom_random(Seed : int, a : int, c : int, m : float)<decides><transacts> : int = 
        return Mod[(a * Seed + c),Int[m]]



    RNG_class<public>:= class:
        var Seed : float = 0.0
        DupeProtection<public>: logic = true
        LCG()<transacts>: float =
            a := 1664525.0
            c := 1013904223.0
            m := Pow(2.0,32.0)
            set Seed = extensions_module.FMod((a*Seed + c),m)
            return Seed/m

        var ILastValue : int = -10000
        GetInt<public>(MinVal : int, MaxVal : int)<transacts>: int =
            for (I := 0..5):
                RetVal := Round[Lerp(MinVal*1.0,MaxVal*1.0,LCG())] or 0
                if (RetVal <> ILastValue or not DupeProtection?):
                    set ILastValue = RetVal
                    return RetVal

            Val := Round[Lerp(MinVal*1.0,MaxVal*1.0,LCG())] or 0
            set ILastValue = Val
            return Val

        SetSeed<public>(NewSeed : float) : void =
            set Seed = NewSeed


        var FLastValue : float = -10000.0
        GetFloat<public>(MinVal : float, MaxVal : float)<transacts>: float =
            for (I := 0..5):
                RetVal := Lerp(MinVal*1.0,MaxVal*1.0,LCG())
                if (RetVal <> FLastValue or not DupeProtection?):
                    set FLastValue = RetVal
                    return RetVal

            Val := Lerp(MinVal*1.0,MaxVal*1.0,LCG())
            set FLastValue = Val
            return Val
            




    SeedBasedShuffle<public>(Seed : int,Input:[]t where t:type)<transacts>:[]t =
        Len := Input.Length-1
        a := 1664525
        c := 1013904223
        m := 4294967296
        var shuffled : []t = for (i := 0..Len){
            RI := Len-i
            Input[RI] or Err("")
        }
        var s : int = Seed
        for (I := 0..Len):
            X := Mod[((a*s+c),m)] or 0
            set s = X
            J := Mod[s,(I+1)] or I
            JVal := shuffled[J] or Err("")
            IVal := shuffled[I] or Err("")
            if:
                set shuffled[J] = IVal
                set shuffled[I] = JVal
        return shuffled





spatial_module := module:

    using { /Verse.org/SpatialMath }
    (From : transform).MakeDelta<public>(To : transform) : transform =
        transform:
            Translation :=To.Translation - From.Translation
            Rotation := From.Rotation.Invert()*To.Rotation
            Scale:=To.Scale - From.Scale

    (InTransform : transform).TransformVector<public>(InVector : vector3) : vector3 = 
        InTransform.Translation + (InVector * InTransform.Scale)*InTransform.Rotation

    (InRotation : rotation).UnRotateVector<public>(InVector : vector3) : vector3 =
        InVector*InRotation.Invert()

    (InTransform : transform).InverseTransformVector<public>(InVector : vector3) : vector3 = 
        InTransform.Rotation.UnRotateVector(InVector-InTransform.Translation)/InTransform.Scale
            


    ThreePointBezierCurve<public>(P1 : vector3, P2 : vector3, P3 : vector3, T : float) : vector3 =
        return Pow(1.0-T,2.0)*P1 + 2.0*(1.0-T)*T*P2 + Pow(T,2.0)*P3


    QuadBezier(T : float, P0 : float, P1 : float, P2 : float)<transacts>:float=
        return (1.0 - T) * (1.0 - T) * P0 + 2 * (1.0 - T) * T * P1 + T * T * P2

    QuadBezier_3D<public>(Quality : int, Start : vector3, End : vector3, Mid : vector3):[]vector3=
        Dist := Distance(Start, End)

        X := array{Start.Forward, Mid.Forward, End.Forward}
        Y := array{Start.Left, Mid.Left, End.Left}
        Z := array{Start.Up, Mid.Up, End.Up}

        var tX:float = 0.0
        var tY:float = 0.0
        var tZ:float = 0.0

        var Poss : []vector3 = array{}

        for (i := 1..Quality):
            t := i * (1.0 / (Quality * 1.0))

            if (_X :=QuadBezier(t, X[0], X[1], X[2]);set tX = _X) {}
            if (_Y := QuadBezier(t, Y[0], Y[1], Y[2]);set tY = _Y) {}
            if (_Z := QuadBezier(t, Z[0], Z[1], Z[2]);set tZ = _Z) {}

            Pos := vector3{Forward:=tX, Left:=tY, Up:=tZ}
            set Poss += array{Pos}
        Poss

    (V1 : vector3).Dot<public>(V2 : vector3)<transacts> : float =
        return V1.Forward*V2.Forward + (V1.Left)*(V2.Left) + V1.Up*V2.Up

    (V1 : vector3).Cross<public>(V2 : vector3)<transacts> : vector3 =
        return vector3{Forward:=(V1.Left*-1.0)*V2.Up - V1.Up*(V2.Left*-1.0), Left:=V1.Up*V2.Forward - V1.Forward*V2.Up, Up:=V1.Forward*(V2.Left*-1.0) - (V1.Left*-1.0)*V2.Forward}
    


    operator'-'<public>(LHS : vector3,RHS : float) : vector3 =
        LHS - vector3:
            Forward := RHS
            Left := RHS
            Up := RHS

    operator'+'<public>(LHS : vector3,RHS : float) : vector3 =
        LHS + vector3:
            Forward := RHS
            Left := RHS
            Up := RHS
    

perlin_module := module:

    #-------------------------------------------------------
    #Perlin noise
    #-------------------------------------------------------
    vector2 := class:
        X : float = 0.0
        Y : float = 0.0

    #Perlin noise functions and helpers
        
    Fade<public>(t : float)<transacts> : float =
        return ((6.0*t - 15.0)*t+10.0)*t*t*t





    GetConstantVector<public>(v :int) : vector2 =
        h := BitAnd(v,3)
        if (h = 0):
            return vector2{X:=1.0, Y:=1.0}
        else if (h = 1):

            return vector2{X:=-1.0, Y:=1.0}
        else if (h = 2):
            return vector2{X:=-1.0, Y:=-1.0}
        else:
            return vector2{X:=1.0, Y:=-1.0}



    (V1 : vector2).Dot<public>(V2 : vector2)<transacts> : float =
        return V1.X*V2.X + (V1.Y)*(V2.Y)




    #return rot{}.SetRotation(q1.Rot().Con() * q2.Rot().Con()).Quat()







    Noise2D<public>(InX : float, InY : float,P : []int): float =
        if: 
            X := Mod[Floor[InX],256]
            Y := Mod[Floor[InY],256]
            xf := InX - Floor[InX] * 1.0
            yf := InY - Floor[InY] * 1.0

        then:
            
            topRight := vector2{X:=xf-1.0, Y:=yf-1.0}
            topLeft := vector2{X:=xf, Y:=yf-1.0}
            bottomRight := vector2{X:=xf-1.0, Y:=yf}
            bottomLeft := vector2{X:=xf, Y:=yf}
            
            if:
                valueTopRight := P[P[X+1]+Y+1]
                valueTopLeft := P[P[X]+Y+1]
                valueBottomRight := P[P[X+1]+Y]
                valueBottomLeft := P[P[X]+Y]
            then:
                
                dotTopRight := topRight.Dot(GetConstantVector(valueTopRight))
                dotTopLeft := topLeft.Dot(GetConstantVector(valueTopLeft))
                dotBottomRight := bottomRight.Dot(GetConstantVector(valueBottomRight))
                dotBottomLeft := bottomLeft.Dot(GetConstantVector(valueBottomLeft))
                

                u := Fade(xf)
                v := Fade(yf)
                return Lerp(
                    Lerp(dotBottomLeft, dotTopLeft,v),
                    Lerp(dotBottomRight, dotTopRight,v),u)


            
        
        return -10000.0

    # Generate a random permutation of 0 to 256
    using { /Verse.org/Random }
    MakePermutation<public>(?Seed : ?int = false)<transacts>: []int =
        var table : []int = array{}
        for (i := 0..255):
            set table += array{i}
        if (TrueSeed := Seed?):
            set table = SeedBasedShuffle(TrueSeed,table)
        else:
            set table = Shuffle(table)
        set table = table + table
        return table


using { RNG_module }


extensions_module<public>:= module:
    using { /Verse.org/Simulation }
    using { /Verse.org/SceneGraph }
    using { /Verse.org/SpatialMath }
    (Keyframed : keyframed_movement_component).PlayAnimation<public>(Keyframes : []keyframed_movement_delta)<suspends> : void =
        Keyframed.SetKeyframes(Keyframes,oneshot_keyframed_movement_playback_mode{})
        Keyframed.Play()
        Keyframed.StoppedEvent.Await()



    
    (Input:[k]v where k:subtype(comparable)).RemoveValue<public>(ElementToRemove:v where v:subtype(comparable))<transacts>:[k]v =
        var NewMap : [k]v = map{}
        for (Key -> Value : Input,Value<>ElementToRemove):
            option:
                set NewMap[Key] = Value
        return NewMap


    (Input:[k]v where v:subtype(any)).RemoveKey<public>(KeyToRemove:k where k:subtype(comparable))<transacts>:[k]v =
        var NewMap : [k]v = map{}
        for (Key -> Value : Input,Key<>KeyToRemove):
            option:
                set NewMap[Key] = Value
        return NewMap


    GetDay<public>() : int =
        Seconds := GetSecondsSinceEpoch()
        Round[Seconds/86400.0] or -1




    #=================================================================================
    #----------------------- Encoding and Decoding Base64 -------------------------------
    #=================================================================================
    Base64String : string = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    IntToBase64<public>(Number : int)<transacts>:string=
        var base64 : string = ""
        var Counter : int = 0
        var DecimalNumber : int = Number
        loop:
            if:
                Remainder := Mod[DecimalNumber,64]
                FailableBase64 := array{Base64String[Remainder]} + base64
                set base64 = FailableBase64
                FailableDecimalNumber := Floor[1.0*DecimalNumber / 64.0]
                set DecimalNumber = FailableDecimalNumber
            then:
                if (not DecimalNumber > 0):
                    break
            else:
                break
        return base64


    Base64ToInt<public>(String : string)<transacts>: int =
        var DecimalNumber : int = 0
        for (i -> Char : String):
            if:
                Index := Base64String.Find[Char]
                PrevDecimalNumber := DecimalNumber
                set DecimalNumber = PrevDecimalNumber * 64 + Index
        return DecimalNumber
    #=====================================================================================


    #=================================================================================
    #----------------------- String funcs --------------------------------------------
    #=================================================================================


    StringToInt<public>(String:string)<decides><transacts>:int=
        String <> ""
        String <> "-"
        var Result:int = 0
        Sign:int = String[0] = '-' and -1 or 1
        for (i->Char : String, i > 0 or Sign = 1):
            if (Value:int = CharToInt[Char]):
                set Result = Result * 10 + Value
            else:
                1<>1 #Error
        Result * Sign

    CharToInt<public>(Char : char)<decides><transacts> : int =
        case (Char):
            '0' => 0
            '1' => 1
            '2' => 2
            '3' => 3
            '4' => 4
            '5' => 5
            '6' => 6
            '7' => 7
            '8' => 8
            '9' => 9
            _ => 1<>1 #Error

    StringToFloat<public>(String : string)<decides><transacts>:float =
        String <> ""
        String <> "-"
    
        var Result:float = 0.0
        var Fraction:float = 0.1
        var IsFraction:logic = false
    
        Sign:int = String[0] = '-' and -1 or 1
    
        for (i->Char : String, i > 0 or Sign = 1):
            if (Char = '.'):
                set IsFraction = true
            else if (Value:float = CharToInt[Char] * 1.0):
                if (IsFraction?):
                    set Result = Result + Value * Fraction
                    set Fraction = Fraction * 0.1
                else:
                    set Result = Result * 10.0 + Value
            else:
                #"Failing {Char}")
                1 <> 1 # Error
        Result * Sign
    


    (Input : string).Split<public>(Seperator : char)<transacts>:[]string =
        var SplitArray : []string = array{}
        var CurrentString : string = ""
        for (i -> Char : Input):
            if (Char = Seperator):
                set SplitArray = SplitArray + array{CurrentString}
                set CurrentString = ""
            else:
                set CurrentString += array{Char}
        if (CurrentString <> ""):
            set SplitArray = SplitArray + array{CurrentString}
        return SplitArray

    TruncateFloatToString<public>(Input:float, Decimals:int):[]char = {
        var String:[]char = ToString(Input)

        if:
            DotIndex := String.Find['.']
        then:
            StopIndex := if (Decimals > 0) { Min(DotIndex+Decimals+1,String.Length) } else { DotIndex }
            return String.Slice[0, StopIndex] or "0"
        return "0"
    }
    #=================================================================================









    #------------------------------------------------
    # Grid snap function
    #------------------------------------------------


    GridSnap<public>(vector : vector3, gridSize : float)<transacts> : vector3 =
        if (x := Round[vector.Forward / gridSize] * gridSize,y := Round[vector.Left / gridSize] * gridSize,z := Round[vector.Up / gridSize] * gridSize):
            return vector3{Forward:=x, Left:=y, Up:=z}
        
        return vector3{Forward:=0.0, Left:=0.0, Up:=0.0}

    Snap<public>(V : float, GridSize : float)<transacts> : float =
        return Round[V / GridSize] * GridSize or V

    #------------------------------------------------



    using { /Verse.org/SceneGraph/KeyframedMovement }



    NearlyEqual<public>(A : float, B : float,?Error : float = 0.004)<transacts><decides> : void =
        Abs(A-B) <= Error




    FMod<public>(A : float,B : float)<transacts>: float =
        A - B * (Floor[A / B] or 0)


    ClampAxis(InAngle : float)<transacts>:float=
        var Angle :float = FMod(InAngle, 360.0)*1.0
        if (Angle < 0.0):
            set Angle += 360.0
        return Angle

    NormalizeAxis<public>(InAngle : float)<transacts>: float =
        var Angle : float = ClampAxis(InAngle)
        if (Angle > 180.0):
            set Angle -= 360.0


        return Angle


    FixedTurn<public>(InCurrent : float,InDesired : float,InDeltaRate : float) : float =
        if (InDeltaRate = 0.0):
            return ClampAxis(InCurrent)

        if (InDeltaRate >= 360.0):
            return ClampAxis(InDesired)

        var Result :float= ClampAxis(InCurrent)
        var Current : float = Result
        var Desired :float= ClampAxis(InDesired)

        if (Current > Desired):
            if ((Current - Desired) < 180.0):
                set Result -= Min((Current - Desired), Abs(InDeltaRate))
            else:
                set Result += Min((Desired + 360.0 - Current), Abs(InDeltaRate))
        else:
            if ((Desired - Current) < 180.0):
                set Result += Min((Desired - Current), Abs(InDeltaRate))
            else:
                set Result -= Min((Current + 360.0 - Desired), Abs(InDeltaRate))

        return ClampAxis(Result)


    (FromPoint : vector3).FindLookAtRotation<public>(LookAtPoint : vector3)<transacts>: rotation =
        LookDirection := ((LookAtPoint - FromPoint).MakeUnitVector())
        Yaw := (/Verse.org/SpatialMath:)RadiansToDegrees(ArcTan((LookDirection.Left*-1.0), LookDirection.Forward))
        Pitch := (/Verse.org/SpatialMath:)RadiansToDegrees(ArcTan(LookDirection.Up, Sqrt((LookDirection.Forward * LookDirection.Forward) + ((LookDirection.Left*-1.0) * (LookDirection.Left*-1.0)))))
        Roll := 0.0
        return (/Verse.org/SpatialMath:)MakeRotationFromYawPitchRollDegrees(Yaw, Pitch, Roll)
    




    MakeRotationFromAxes<public>(
        Forward : vector3,
        Right : vector3,
        Up : vector3
    ) : rotation =
    
        OrthoForward := Forward.MakeUnitVector()
    
        OrthoRight :=
            CrossProduct(Up, OrthoForward)
            .MakeUnitVector()
    
        OrthoUp :=
            CrossProduct(OrthoForward, OrthoRight)
            .MakeUnitVector()
    
        Yaw :=
            ArcTan(
                OrthoForward.Left,
                OrthoForward.Forward
            )
    
        HorizontalMagnitude :=
            Sqrt(
                Pow(OrthoForward.Forward, 2.0)
                + Pow(OrthoForward.Left, 2.0)
            )
    
        Pitch :=
            ArcTan(
                OrthoForward.Up,
                HorizontalMagnitude
            )
    
        BaseRotation :=
            MakeRotationFromYawPitchRollRadians(
                Yaw,
                Pitch,
                0.0
            )
    
        CurrentUp :=
            BaseRotation.GetUpAxis()
    
        RollCorrection :=
            MakeShortestRotationBetween(
                CurrentUp,
                OrthoUp
            )
    
        return RollCorrection * BaseRotation

        

    (A : rotation).Equals<public>(B : rotation,?Error : float = 0.004) <transacts><decides> : void =
        Distance(A.GetAxis(),B.GetAxis()) <= Error
        Abs(A.GetAngleRadians()-B.GetAngleRadians()) <= Error



