using System;
using UnityEngine;
namespace Ashenfall {
 public sealed class PlayerStats : MonoBehaviour {
  [SerializeField] private int level=1, experience=0;
  public int Level=>level; public int Experience=>experience;
  public int ExperienceToNextLevel=>level*100;
  public event Action OnProgressChanged;
  public void AddExperience(int amount){
   experience+=Mathf.Max(0,amount);
   while(experience>=ExperienceToNextLevel){experience-=ExperienceToNextLevel;level++;Debug.Log($"Level up! You are now level {level}.");}
   OnProgressChanged?.Invoke();
  }
 }
}