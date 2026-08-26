using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Fortnite.com/Characters }
using { gc3_assets  }
gc_camera_component:= class<final_super>(component):
    Agent : agent



    OnSimulate<override>()<suspends>: void =
        if:
            Camera := Entity.GetComponent[camera_component]
            CameraDirector := Agent.GetComponent[camera_director_component]
            CameraManager := Entity.GetParent[].GetComponent[gc_fort_camera_manager_component]
            Cancel := CameraDirector.AddCamera[Camera,CameraManager.Priority]
        then:
            Print("Camera simulating")
            defer:
                Cancel.Cancel()
            loop:
                if (FortChar := Agent.GetFortCharacter[]):
                    FortChar.EliminatedEvent().Await()
                    if (CameraManager.RemoveOnElimination?):
                        Print("Stopped camera")
                        CameraManager.Leave(Agent)
                    loop: #Await respawn
                        Sleep(0.5)
                        if (Agent.GetFortCharacter[].GetEntity[]):
                            break
                    CameraManager.AddModifier(Camera)
                else:
                    Sleep(10.0)
        else:
            Print("Unable to simulate")