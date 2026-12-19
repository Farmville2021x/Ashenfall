using UnityEngine;
namespace Ashenfall {
 public sealed class SimpleHUD:MonoBehaviour {
  [SerializeField] private PlayerStats stats;[SerializeField] private Health health;[SerializeField] private LootWallet wallet;private GUIStyle style;
  private void OnGUI(){
   if(style==null)style=new GUIStyle(GUI.skin.label){fontSize=18,normal={textColor=Color.white}};
   if(stats==null||health==null)return;GUI.Box(new Rect(16,16,300,118),"ASHENFALL");
   GUI.Label(new Rect(30,44,270,24),$"Level {stats.Level} | XP {stats.Experience}/{stats.ExperienceToNextLevel}",style);
   GUI.Label(new Rect(30,70,270,24),$"Health: {health.CurrentHealth:0}/{health.MaxHealth:0}",style);
   GUI.Label(new Rect(30,96,270,24),$"Gold: {(wallet!=null?wallet.Gold:0)} | LMB: Attack | E: Loot",style);
  }
 }
}