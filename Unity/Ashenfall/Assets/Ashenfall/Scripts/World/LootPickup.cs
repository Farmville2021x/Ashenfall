using UnityEngine;
namespace Ashenfall {
 public sealed class LootPickup:MonoBehaviour {
  [SerializeField] private int goldAmount=5;[SerializeField] private float pickupRadius=2f;private Transform player;
  private void Update(){
   if(player==null){PlayerController found=FindFirstObjectByType<PlayerController>();if(found!=null)player=found.transform;return;}
   transform.Rotate(0,80f*Time.deltaTime,0,Space.World);
   if(Vector3.Distance(transform.position,player.position)<=pickupRadius&&Input.GetKeyDown(KeyCode.E)){LootWallet wallet=player.GetComponent<LootWallet>();if(wallet!=null)wallet.AddGold(goldAmount);Destroy(gameObject);}
  }
 }
}