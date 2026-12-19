using UnityEngine;
namespace Ashenfall {
 [RequireComponent(typeof(Health))]
 public sealed class EnemyAI:MonoBehaviour {
  [SerializeField] public Transform target;[SerializeField] private float noticeRange=12f,attackRange=1.8f,moveSpeed=2.6f,damage=8f,attackCooldown=1.4f;
  [SerializeField] private GameObject lootPrefab;
  private float nextAttack;private bool dropped;
  private void Update(){
   if(target==null)return;Vector3 offset=target.position-transform.position;offset.y=0;float distance=offset.magnitude;
   if(distance>noticeRange||distance<.001f)return;
   transform.rotation=Quaternion.Slerp(transform.rotation,Quaternion.LookRotation(offset.normalized),8f*Time.deltaTime);
   if(distance>attackRange)transform.position+=offset.normalized*moveSpeed*Time.deltaTime;
   else if(Time.time>=nextAttack){nextAttack=Time.time+attackCooldown;Health h=target.GetComponent<Health>();if(h!=null)h.TakeDamage(damage,gameObject);}
  }
  public void DropLoot(){if(dropped)return;dropped=true;if(lootPrefab!=null)Instantiate(lootPrefab,transform.position+Vector3.up*.35f,Quaternion.identity);}
 }
}