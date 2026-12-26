class_name InductionCoach extends CoopCoach
# In the course, that forks can be swapped is for the eighth room to teach.

func may_trade(me: Player) -> bool:
	return (level as Induction).stretch("8").to_local(me.global_position).z < -20.0
