extends RefCounted

## The four fingers share one continuous surface on the postman mesh.
## Curl them together about the knuckle line so the retargeted clips cannot
## pull adjacent vertices in opposite directions. The arm rig owns the wrist.
const CURL_DEGREES := [7.0, 6.0, 3.0]
# Local Y runs from the wrist to the knuckles on both hands. Keep the
# silhouette a little slimmer than the cuff without shortening the forearm.
const PALM_SCALE := Vector3(0.90, 0.94, 0.90)

var _hands := PackedInt32Array()
var _bones := PackedInt32Array()
var _poses: Array[Transform3D] = []

func bind(rig: Skeleton3D) -> void:
	_hands.clear()
	_bones.clear()
	_poses.clear()
	for side: String in ["L_", "R_"]:
		var hand := rig.find_bone(side + "Hand")
		var index := rig.find_bone(side + "Index1")
		var pinky := rig.find_bone(side + "Pinky1")
		if hand < 0 or index < 0 or pinky < 0:
			continue
		_hands.append(hand)
		var across := rig.get_bone_global_rest(index).origin - rig.get_bone_global_rest(pinky).origin
		var axis := across.normalized() * (-1.0 if side == "L_" else 1.0)
		for finger: String in ["Thumb", "Index", "Mid", "Ring", "Pinky"]:
			for joint in CURL_DEGREES.size():
				var bone := rig.find_bone(side + finger + str(joint + 1))
				if bone < 0:
					continue
				var pose := rig.get_bone_rest(bone)
				if finger != "Thumb" and not axis.is_zero_approx():
					# Left and right phalanges have different local bone axes.
					var local_axis := rig.get_bone_global_rest(bone).basis.inverse() * axis
					pose.basis *= Basis(local_axis.normalized(), deg_to_rad(CURL_DEGREES[joint]))
				_bones.append(bone)
				_poses.append(pose)

func apply(rig: Skeleton3D) -> void:
	for hand in _hands:
		rig.set_bone_pose_scale(hand, PALM_SCALE)
	for i in _bones.size():
		rig.set_bone_pose(_bones[i], _poses[i])
