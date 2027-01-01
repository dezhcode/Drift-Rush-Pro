extends RefCounted
# Chainage (distance along the road) is independent of screen Y. A deck and
# the road below occupy the same XY but have widely separated chainages.
var lengths:=PackedFloat32Array()
var tangents:=PackedVector2Array()
var points:=PackedVector2Array()
var segment:=0
var distance:=0.
var end_distance:=0.

func build(path:PackedVector2Array):
    points=path
    lengths.clear()
    tangents.clear()
    lengths.append(0.)
    var total=0.
    for i in path.size()-1:
        var v=path[i+1]-path[i]
        total+=v.length()
        tangents.append(v.normalized())
        lengths.append(total)
    end_distance=total-96.
    reset()

func reset():
    distance=212.
    segment=clampi(lengths.bsearch(distance)-1,0,tangents.size()-1)

# A physics step travels at most a few sample intervals. A walk from the
# last solution also keeps the two axles on the active branch of a crossing.
func _local(p:Vector2,limit:int)->int:
    var i=segment
    if (p-points[i]).dot(tangents[i])<0.:
        var left=maxi(0,segment-limit)
        while i>left and (p-points[i]).dot(tangents[i])<0.:i-=1
    else:
        var right=mini(segment+limit,tangents.size()-1)
        while i<right and (p-points[i+1]).dot(tangents[i])>0.:i+=1
    return i

func update(p:Vector2):
    segment=_local(p,8)
    distance=clampf(lengths[segment]+(p-points[segment]).dot(tangents[segment]),lengths[segment],lengths[segment+1])

func clearance(p:Vector2)->float:
    var i=_local(p,25)
    var v=p-points[i]
    var t=tangents[i]
    var q=clampf(t.dot(v),0.,lengths[i+1]-lengths[i])
    return (v-t*q).length()
