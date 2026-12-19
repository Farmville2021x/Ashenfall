using UnityEngine;
namespace Ashenfall {
 [RequireComponent(typeof(CharacterController))]
 public sealed class PlayerController:MonoBehaviour {
  [SerializeField] private float moveSpeed=6f, rotationSpeed=14f;
  [SerializeField] private Transform cameraTransform;
  private CharacterController controller;
  private void Awake(){controller=GetComponent<CharacterController>();if(cameraTransform==null&&Camera.main!=null)cameraTransform=Camera.main.transform;}
  private void Update(){Move();FaceMouse();}
  private void Move(){
   float x=Input.GetAxisRaw("Horizontal"),z=Input.GetAxisRaw("Vertical");
   Vector3 input=new(x,0f,z);
   if(cameraTransform!=null){Vector3 forward=Vector3.ProjectOnPlane(cameraTransform.forward,Vector3.up).normalized;Vector3 right=Vector3.ProjectOnPlane(cameraTransform.right,Vector3.up).normalized;input=forward*z+right*x;}
   controller.SimpleMove(input.normalized*moveSpeed);
  }
  private void FaceMouse(){
   if(Camera.main==null)return;Ray ray=Camera.main.ScreenPointToRay(Input.mousePosition);Plane ground=new(Vector3.up,transform.position);
   if(!ground.Raycast(ray,out float distance))return;Vector3 direction=ray.GetPoint(distance)-transform.position;direction.y=0f;
   if(direction.sqrMagnitude<.001f)return;transform.rotation=Quaternion.Slerp(transform.rotation,Quaternion.LookRotation(direction),rotationSpeed*Time.deltaTime);
  }
 }
}