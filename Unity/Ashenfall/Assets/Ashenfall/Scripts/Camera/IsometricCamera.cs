using UnityEngine;
namespace Ashenfall {
 public sealed class IsometricCamera : MonoBehaviour {
  [SerializeField] private Transform target;
  [SerializeField] private Vector3 offset = new(0f,13f,-9f);
  [SerializeField] private float followSharpness=10f, pitch=55f;
  private void LateUpdate(){ if(target==null)return; transform.position=Vector3.Lerp(transform.position,target.position+offset,followSharpness*Time.deltaTime); transform.rotation=Quaternion.Euler(pitch,0f,0f); }
 }
}