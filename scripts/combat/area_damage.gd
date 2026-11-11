class_name AreaDamage
extends RefCounted
## 반경 피해(폭발) 계산. 중심에서 가장자리로 갈수록 약해지고, 벽 뒤는 맞지 않는다.

## 반경 안의 플레이어와(원하면) 적에게 피해를 준다. source 는 피해를 준 주체(통계·무시 대상).
static func explode(world_node: Node3D, center: Vector3, radius: float, center_damage: float, edge_damage: float,
		source: Node, hurts_enemies: bool, ignore: Node = null) -> void:
	var space: PhysicsDirectSpaceState3D = world_node.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE
	var tree: SceneTree = world_node.get_tree()
	var targets: Array[Node] = tree.get_nodes_in_group(&"player")
	if hurts_enemies:
		targets.append_array(tree.get_nodes_in_group(Enemy.ACTIVE_GROUP))
	for node: Node in targets:
		if node == ignore:
			continue
		var body: Node3D = node
		var point: Vector3 = body.global_position + Vector3(0.0, 1.0, 0.0)
		var distance: float = center.distance_to(point)
		if distance > radius:
			continue
		query.from = center + Vector3(0.0, 0.4, 0.0)
		query.to = point
		if not space.intersect_ray(query).is_empty():
			continue
		var info: DamageInfo = DamageInfo.new()
		info.amount = lerpf(center_damage, edge_damage, distance / radius)
		info.zone = Hitbox.Zone.BODY
		info.hit_position = point
		info.direction = (point - center).normalized()
		info.distance = distance
		info.source = source
		if body is Enemy:
			(body as Enemy).health.apply_damage(info)
		elif body.has_method(&"take_damage"):
			body.call(&"take_damage", info)
