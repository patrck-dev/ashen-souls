class_name LightweightEnemyProfile
extends EnemyStats

@export_range(0.0, 360.0, 1.0, "or_greater") var detection_radius := 120.0
@export_range(0.016, 2.0, 0.001, "or_greater") var target_search_interval := 0.20
@export_range(0.01, 1.0, 0.01, "or_greater") var attack_pose_seconds := 0.15
