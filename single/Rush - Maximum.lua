--Rush Duel puzzle: Maximum Summon
--Maximum Summon "Wyrm Excavator the Heavy Cavalry Draco" with its [L] and [R] pieces and attack directly.
Debug.SetAIName("Rush Rookie")
Debug.ReloadFieldBegin(DUEL_ATTACK_FIRST_TURN+DUEL_SIMPLE_AI+DUEL_RUSH,5)
Debug.SetPlayerInfo(0,8000,0,0)
Debug.SetPlayerInfo(1,3500,0,0)
--hand 0
Debug.AddCard(160004021,0,0,LOCATION_HAND,0,POS_FACEDOWN)
Debug.AddCard(160004022,0,0,LOCATION_HAND,0,POS_FACEDOWN)
Debug.AddCard(160004023,0,0,LOCATION_HAND,0,POS_FACEDOWN)
--deck 0
Debug.AddCard(160001000,0,0,LOCATION_DECK,0,POS_FACEDOWN)
Debug.AddCard(160001000,0,0,LOCATION_DECK,0,POS_FACEDOWN)
Debug.AddCard(160001000,0,0,LOCATION_DECK,0,POS_FACEDOWN)
--deck 1
Debug.AddCard(160001000,1,1,LOCATION_DECK,0,POS_FACEDOWN)
Debug.AddCard(160001000,1,1,LOCATION_DECK,0,POS_FACEDOWN)
Debug.ReloadFieldEnd()
Debug.ShowHint("Maximum Summon your monster (3 cards from your hand) and win this turn!")
aux.BeginPuzzle()
