class_name BonePose
extends RefCounted
## Põe ossos em lugares do mundo. Usado pelos bichos animados por código.


## Coloca o osso no ponto e o vira: -Z de facing é a frente do modelo.
static func put(skeleton: Skeleton3D, bone: int, at: Vector3, facing: Basis) -> void:
	var to_skeleton := skeleton.global_transform.affine_inverse()
	skeleton.set_bone_pose_position(bone, to_skeleton * at)
	skeleton.set_bone_pose_rotation(bone, (to_skeleton.basis * facing * skeleton.get_bone_rest(bone).basis).get_rotation_quaternion())


## Base virada para uma direção, mesmo se ela coincidir com o "para cima".
static func facing(direction: Vector3, up: Vector3) -> Basis:
	direction = direction.normalized()
	if absf(direction.dot(up.normalized())) > 0.98:
		up = up + Vector3(0.31, 0.17, 0.43)
	return Basis.looking_at(direction, up)


## Dobra um membro de duas partes até a ponta; bend diz para onde vai a junta.
## Devolve onde a ponta de fato chegou.
static func limb(skeleton: Skeleton3D, bones: Array, lengths: Vector2, root: Vector3, tip: Vector3, bend: Vector3) -> Vector3:
	var reach := tip - root
	var length := clampf(reach.length(), absf(lengths.x - lengths.y) + 0.01, (lengths.x + lengths.y) * 0.995)
	var along := reach.normalized()
	var side := (bend - along * along.dot(bend)).normalized()
	var angle := acos(clampf((lengths.x * lengths.x + length * length - lengths.y * lengths.y) / (2.0 * lengths.x * length), -1.0, 1.0))
	var joint := root + (along * cos(angle) + side * sin(angle)) * lengths.x
	var end := root + along * length
	put(skeleton, bones[0], root, facing(joint - root, side))
	put(skeleton, bones[1], joint, facing(end - joint, side))
	return end


## Gira uma direção para outra aos poucos. O slerp nativo acusa erro quando as
## duas quase coincidem, o que aqui é o caso mais comum.
static func turn(from: Vector3, to: Vector3, weight: float) -> Vector3:
	var next := from.lerp(to, weight)
	if next.length_squared() < 0.01:
		# Direções opostas: sai do impasse por um dos lados.
		next = next + from.cross(Vector3(0.31, 0.90, 0.17)) * 0.5
	return next.normalized()
