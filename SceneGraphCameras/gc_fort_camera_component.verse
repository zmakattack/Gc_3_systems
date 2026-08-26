using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Fortnite.com/Game }
using { /Fortnite.com/SceneGraphCameras }
using { /Fortnite.com/Characters }
using { gc3_assets}
using { entity_module }
using { session_module }
using { participatable }
using { /Verse.org/SpatialMath }
activation_phase := enum:
    None
    Always
    PreGameOnly
    GameplayOnly
camera_settings := class<abstract>:
    @editable NearClippingPlaneDistance : float = 0.0
    @editable FarClippingPlaneDistance : float = Inf
    CreateCamera<public>(Entity : entity) : camera_component
physical_camera := class(camera_settings):
    @editable Body : camera_body = camera_body{}
    @editable Lens : camera_lens = camera_lens{}
    CreateCamera<override>(Entity : entity) : camera_component =
        physical_camera_component:
            Entity := Entity
            Body:=Body
            Lens:=Lens
            NearClippingPlaneDistance:=NearClippingPlaneDistance
            FarClippingPlaneDistance:=FarClippingPlaneDistance

perspective_camera := class(camera_settings):
    @editable FieldOfViewDegrees : float = 90.0
    CreateCamera<override>(Entity : entity) : camera_component =
        perspective_camera_component:
            Entity := Entity
            FieldOfViewDegrees:=FieldOfViewDegrees
            NearClippingPlaneDistance:=NearClippingPlaneDistance
            FarClippingPlaneDistance:=FarClippingPlaneDistance

orthographic_camera := class(camera_settings):
    @editable OrthographicProjectionWidth : float = 1000.0
    CreateCamera<override>(Entity : entity) : camera_component =
        orthographic_camera_component:
            Entity := Entity
            OrthographicProjectionWidth:=OrthographicProjectionWidth
            NearClippingPlaneDistance:=NearClippingPlaneDistance
            FarClippingPlaneDistance:=FarClippingPlaneDistance


gc_fort_camera_manager_component := class<final_super>(participatable_component):
    @editable CameraType : camera_settings = perspective_camera{}
    @editable Priority : int = 1
    @editable EnabledDuringPhase : activation_phase = activation_phase.GameplayOnly
    @editable RemoveOnElimination : logic = false
    @editable AddToPlayersOnStart : logic = true

    var OverrideFocusTarget : ?entity = false

    FocusTargetUpdated : event(?entity) = event(?entity){}
    AwaitTargetUpdate<public>()<suspends> : ?entity = FocusTargetUpdated.Await()
    FocusOnEntity<public>(Target : entity) : void =
        set OverrideFocusTarget = option{Target}
        FocusTargetUpdated.Signal(OverrideFocusTarget)
    ResetFocusTarget<public>() : void =
        set OverrideFocusTarget = false
        FocusTargetUpdated.Signal(OverrideFocusTarget)

    var RunningCameraStacks : [camera_component]cancelable = map{}
    OnEndSimulation<override>() : void =
        Disable()
    OnSimulate<override>()<suspends> : void =
        sync:
            loop:
                Result := AwaitTargetUpdate()
                for (Stack : RunningCameraStacks):
                    Stack.Cancel()
                set RunningCameraStacks = map{}
                for:
                    Child : Entity.GetEntities()
                    Camera := Child.GetComponent[camera_component]
                do:
                    AddModifier(Camera)
            block:
                case (EnabledDuringPhase):
                    activation_phase.None => {}
                    activation_phase.Always =>
                        Enable()
                    activation_phase.PreGameOnly =>
                        Enable()
                        Entity.AwaitRoundStart()
                        Disable()
                    activation_phase.GameplayOnly =>
                        Entity.AwaitRoundStart()
                        Print("Round started")
                        Enable()
                Sleep(Inf)

    var<private>Enabled<public> : logic = false
    Disable<public>() : void =
        set Enabled = false
        for (Participant : EntitiesParticipating,Agent := Participant.FindAgent[]):
            RemoveFrom(Agent)
        for (Stack : RunningCameraStacks):
            Stack.Cancel()
        set RunningCameraStacks = map{}

    Enable<public>(): void =
        set Enabled = true
        Print("There are {EntitiesParticipating.Length} participants")
        for (Participant : EntitiesParticipating,Agent := Participant.FindAgent[]):
            AddTo(Agent)


    CanJoin<override>(InEntity : entity)<transacts><decides> : void =
        player[InEntity.FindAgent[]]
        (super:)CanJoin[InEntity]

    Joined<override>(InEntity : entity) : void =
        if (Agent := InEntity.FindAgent[],Enabled?):
            Print("Joined while enabled")
            AddTo(Agent)

    Left<override>(InEntity : entity) : void =
        if (Agent := InEntity.FindAgent[]):
            RemoveFrom(Agent)



    AddModifier<public>(Camera : camera_component) : void =
        Focus := GetFocusEntity(Camera)
        Modifier := ConstructModifier(Camera)
        if (ExistingStack := RunningCameraStacks[Camera]):
            ExistingStack.Cancel()
        Stack := Camera.CameraModifiers.AddModifier(Modifier,1)
        if:
            set RunningCameraStacks[Camera] = Stack

    GetFocusEntity<public>(Camera : camera_component) : entity =
        OverrideFocusTarget? or Camera.Entity.GetComponent[gc_camera_component].Agent.GetFortCharacter[].GetEntity[] or Entity
    

    ConstructModifier<public>(Camera : camera_component) : camera_modifier =
        Focus := GetFocusEntity(Camera)
        Print(ToDiagnostic(Self) + " == " + ToDiagnostic(Focus))
        fort_orbit_camera_modifier{TargetEntity:=Focus,CameraDistanceCentimeters:=600.0}

    AddTo<public>(Agent : agent) : void =
        CameraEntity := entity{}
        CameraEntity.SetGlobalTransform(Entity.GetGlobalTransform())
        Camera := CameraType.CreateCamera(CameraEntity)
        Comp := gc_camera_component{Entity:=CameraEntity,Agent:=Agent}
        CameraEntity+Comp+Camera
        Entity+CameraEntity
        AddModifier(Camera)
        
    RemoveFrom<public>(Agent : agent) : void =
        if:
            Camera := first:
                E : Entity.FindDescendantComponents(gc_camera_component)
                E.Agent = Agent
                E.Entity
        then:
            Camera.RemoveFromParent()

orbit_camera_manager_component := class(gc_fort_camera_manager_component):
    @editable BoomArmOffsetCentimeters : vector3 = vector3{}
    @editable BoomArmMaxForwardInterpolationFactor : float = 1.0
    @editable BoomArmMaxBackwardInterpolationFactor : float = 1.0
    @editable ForwardDampingFactor : float = 5.0
    @editable LateralDampingFactor : float = 5.0
    @editable VerticalDampingFactor : float = 5.0
    @editable EnableCollision : logic = true
    @editable CollisionSphereRadiusCentimeters : float = 10.0
    @editable CameraDistanceCentimeters : float = 500.0
    @editable CameraHeightCentimeters : float = 100.0
    @editable PositionOffsetCentimeters : vector3 = vector3{}

    ConstructModifier<override>(Camera : camera_component) : camera_modifier =
        Focus := GetFocusEntity(Camera)
        fort_orbit_camera_modifier:
            TargetEntity := Focus
            BoomArmOffsetCentimeters := BoomArmOffsetCentimeters
            BoomArmMaxForwardInterpolationFactor := BoomArmMaxForwardInterpolationFactor
            BoomArmMaxBackwardInterpolationFactor := BoomArmMaxBackwardInterpolationFactor
            ForwardDampingFactor := ForwardDampingFactor
            LateralDampingFactor := LateralDampingFactor
            VerticalDampingFactor := VerticalDampingFactor
            EnableCollision := EnableCollision
            CollisionSphereRadiusCentimeters := CollisionSphereRadiusCentimeters
            CameraDistanceCentimeters := CameraDistanceCentimeters
            CameraHeightCentimeters := CameraHeightCentimeters
            PositionOffsetCentimeters := PositionOffsetCentimeters

fixed_point_camera_manager_component := class(gc_fort_camera_manager_component):
    @editable CanYaw : logic = false
    @editable CanPitch : logic = true
    @editable SnapToIdealFramingOnEnable : logic = false
    @editable ReframeDampingFactor : float = 0.0
    @editable LowReframeDampingFactor : ?float = false
    @editable TargetMovementAnticipationTimeSeconds : float = 0.0
    @editable IdealFramingLocationScreenSpaceLeft : float = 0.5
    @editable IdealFramingLocationScreenSpaceUp : float = 0.5
    @editable ReengageTimeSeconds : float = 0.0
    @editable DeadZoneScreenSpaceLeft : float = 0.0
    @editable DeadZoneScreenSpaceRight : float = 0.0
    @editable DeadZoneScreenSpaceTop : float = 0.0
    @editable DeadZoneScreenSpaceBottom : float = 0.0
    @editable SoftZoneScreenSpaceLeft : float = 0.0
    @editable SoftZoneScreenSpaceRight : float = 0.0
    @editable SoftZoneScreenSpaceTop : float = 0.0
    @editable SoftZoneScreenSpaceBottom : float = 0.0

    ConstructModifier<override>(Camera : camera_component) : camera_modifier =
        Focus := GetFocusEntity(Camera)
        fort_fixed_point_camera_modifier:
            TargetEntities := array{Focus}
            CanYaw := CanYaw
            CanPitch := CanPitch
            SnapToIdealFramingOnEnable := SnapToIdealFramingOnEnable
            ReframeDampingFactor := ReframeDampingFactor
            LowReframeDampingFactor := LowReframeDampingFactor
            TargetMovementAnticipationTimeSeconds := TargetMovementAnticipationTimeSeconds
            IdealFramingLocationScreenSpaceLeft := IdealFramingLocationScreenSpaceLeft
            IdealFramingLocationScreenSpaceUp := IdealFramingLocationScreenSpaceUp
            ReengageTimeSeconds := ReengageTimeSeconds
            DeadZoneScreenSpaceLeft := DeadZoneScreenSpaceLeft
            DeadZoneScreenSpaceRight := DeadZoneScreenSpaceRight
            DeadZoneScreenSpaceTop := DeadZoneScreenSpaceTop
            DeadZoneScreenSpaceBottom := DeadZoneScreenSpaceBottom
            SoftZoneScreenSpaceLeft := SoftZoneScreenSpaceLeft
            SoftZoneScreenSpaceRight := SoftZoneScreenSpaceRight
            SoftZoneScreenSpaceTop := SoftZoneScreenSpaceTop
            SoftZoneScreenSpaceBottom := SoftZoneScreenSpaceBottom



fixed_angle_camera_manager_component := class(gc_fort_camera_manager_component):
    @editable RotationOffset : rotation = rotation{}
    @editable CameraDistanceCentimeters : float = 500.0
    
    @editable PositionOffsetCentimeters : vector3 = vector3{}
    @editable ForwardDampingFactor : float = 0.0
    @editable LateralDampingFactor : float = 0.0
    @editable VerticalDampingFactor : float = 0.0
    @editable EnableCollision : logic = true
    @editable CollisionSphereRadiusCentimeters : float = 10.0
    @editable CollisionSafePositionOffsetCentimeters : vector3 = vector3{}

    ConstructModifier<override>(Camera : camera_component) : camera_modifier =
        Focus := GetFocusEntity(Camera)
        fort_fixed_angle_camera_modifier:
            TargetEntity := Focus
            RotationOffset:=RotationOffset
            CameraDistanceCentimeters := CameraDistanceCentimeters
            PositionOffsetCentimeters := PositionOffsetCentimeters
            ForwardDampingFactor := ForwardDampingFactor
            LateralDampingFactor := LateralDampingFactor
            VerticalDampingFactor := VerticalDampingFactor
            EnableCollision := EnableCollision
            CollisionSphereRadiusCentimeters := CollisionSphereRadiusCentimeters
            CollisionSafePositionOffsetCentimeters := CollisionSafePositionOffsetCentimeters