using System;
using UnityEngine;
namespace Ashenfall {
 public sealed class Health:MonoBehaviour {
  [SerializeField] private float maxHealth=60f;[SerializeField] private bool destroyOnDeath=true;
  public float CurrentHealth{get;private set;} public float MaxHealth=>maxHealth;public bool IsDead{get;private set;}
  public event Action<Health> OnDied;public event Action<float,float> OnHealthChanged;
  private void Awake()=>CurrentHealth=maxHealth;
  public void TakeDamage(float amount,GameObject source){
   if(IsDead||amount<=0)return;CurrentHealth=Mathf.Max(0,CurrentHealth-amount);OnHealthChanged?.Invoke(CurrentHealth,maxHealth);
   if(CurrentHealth<=0)Die(source);
  }
  public void SetMaxHealth(float value,bool refill){maxHealth=Mathf.Max(1,value);CurrentHealth=refill?maxHealth:Mathf.Min(CurrentHealth,maxHealth);OnHealthChanged?.Invoke(CurrentHealth,maxHealth);}
  private void Die(GameObject killer){
   if(IsDead)return;IsDead=true;OnDied?.Invoke(this);
   if(GetComponent<EnemyAI>()!=null&&killer!=null){PlayerStats stats=killer.GetComponent<PlayerStats>();if(stats!=null)stats.AddExperience(25);}
   EnemyAI enemy=GetComponent<EnemyAI>();if(enemy!=null)enemy.DropLoot();
   if(destroyOnDeath)Destroy(gameObject,.15f);
  }
 }
}