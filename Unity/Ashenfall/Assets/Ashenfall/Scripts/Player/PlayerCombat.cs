using UnityEngine;
namespace Ashenfall {
 public sealed class PlayerCombat:MonoBehaviour {
  [SerializeField] private float attackRange=3.2f,attackDamage=25f,attacksPerSecond=1.25f;
  [SerializeField] private LayerMask enemyLayers=~0;
  private float nextAttackTime;
  private void Update(){if(Input.GetMouseButton(0)&&Time.time>=nextAttackTime){nextAttackTime=Time.time+1f/Mathf.Max(.1f,attacksPerSecond);Attack();}}
  private void Attack(){
   Collider[] hits=Physics.OverlapSphere(transform.position,attackRange,enemyLayers);Health best=null;float bestDistance=float.MaxValue;
   foreach(Collider hit in hits){if(hit.transform.root==transform.root)continue;Health h=hit.GetComponentInParent<Health>();if(h==null||h.IsDead)continue;
    Vector3 direction=h.transform.position-transform.position;direction.y=0f;if(Vector3.Dot(transform.forward,direction.normalized)<.15f)continue;
    float d=direction.sqrMagnitude;if(d<bestDistance){bestDistance=d;best=h;}
   }
   if(best!=null)best.TakeDamage(attackDamage,gameObject);
  }
 }
}