using UnityEngine;
namespace Ashenfall {
 public sealed class LootWallet : MonoBehaviour {
  public int Gold {get;private set;}
  public void AddGold(int amount){Gold+=Mathf.Max(0,amount);Debug.Log($"Gold: {Gold}");}
 }
}