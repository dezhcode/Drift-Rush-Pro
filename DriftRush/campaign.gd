extends RefCounted

# Only published seasons carry races. Finishing the current season (including
# in practice) can never turn an unreleased slot into a playable event.
const SLOTS := 10
const RELEASED := [1]
const CURRENT := 1
const PER_PAGE := 12
const CUE_SECONDS := 0.2083

# Ordered section IDs from route.json. Never reorder save slots 01–24.
const ROUTES = [
    [0], [1], [2], [3,0], [4,1], [9,3], [6,2], [7,4],
    [8,6,3], [4,2,7], [5,0,9,1], [7,5,4,3,2],
    [3,5,0], [8,6,1], [4,3,7], [5,2,4], [1,7,9,0], [6,2,3,5],
    [7,1,4,6], [0,2,5,3,7], [4,7,1,2], [9,6,2,7], [2,7,4,3,1], [6,8,7,9,5],
    [0,1,2], [1,3,6], [2,0,4], [3,1,5], [4,6,0], [5,7,3],
    [6,0,2,1], [7,3,4], [8,0,6], [9,5,1], [3,6,2,8], [0,9,4,7],
    [2,6,3], [3,7,1,0], [4,5,2], [5,1,6,3], [6,3,8,0], [7,0,9],
    [8,3,1,4], [9,4,6,2], [0,3,7,5], [1,6,2,8], [4,0,5,9], [6,7,8,3,0],
    [7,6,1,3], [8,2,0,4], [9,1,7,3], [0,6,4,8], [1,2,9,5], [2,8,3,6],
    [3,9,6,0], [4,8,1,7], [5,6,3,9], [6,4,7,0,2], [9,2,8,1,5], [0,3,8,6,9],
    [0,4,1,6], [1,5,0,3], [2,4,8,7], [3,0,6,9], [4,2,0,5], [5,7,1,4], [6,9,3,2], [7,4,0,8], [8,1,5,6], [9,0,2,4],
    [0,5,9,6], [1,6,4,3], [2,7,0,5], [3,8,1,6], [4,9,2,7], [5,0,4,8], [6,1,7,9], [7,2,6,0], [8,3,5,9], [9,6,4,1,7]
]
const NAMES = [
    "Green Valley", "Rainforest", "Pine Hills", "Autumn Run", "Misty Woods", "Maple Loop",
    "Snow Pass", "Shadow Grove", "Sky Loop", "Switchbacks", "Four Seasons", "Forest Finale",
    "Gold Rush", "Clover Pass", "Nightfall", "Cinder Ridge", "Frost Line", "Alpine Sprint",
    "Summit Pass", "Endurance", "Wild Circuit", "Redline Loop", "Apex Trial", "Grand Prix",
    "Oak Valley", "Rain Crest", "Pine Ridge", "Amber Run", "Silver Mist", "Copper Hill",
    "Ice Creek", "Black Pine", "Cloud Pass", "Maple Rise", "Sunset Bend", "Night Trail",
    "High Pines", "Dusk Run", "Fog Hollow", "Ember Pass", "Snow Drift", "Raven Wood",
    "Blue Sky", "Twin Peaks", "Daybreak", "Rain Shadow", "Fern Valley", "North Star",
    "Wolf Ridge", "High Arc", "Rust Valley", "Clearwater", "Rain Dance", "Timberline",
    "Gold Leaf", "Silent Peak", "Last Light", "Polar Run", "Victory Lap", "Final Rush",
    "Forest Gate", "Rain Bend", "Pine Arc", "Maple Crest", "Mist Run", "Copper Pass", "Ice Ridge", "Raven Pass", "Sky Drift", "Golden Loop",
    "Cedar Run", "Dawn Ridge", "Wild Pines", "Dusk Trail", "River Loop", "Ember Ridge", "Frost Circuit", "Shadow Pass", "Cloud Finale", "Season Finale"
]
# 0 = dawn, 1 = day, 2 = dusk, 3 = night.
const SKY = [
    1,0,1,2,0,2,1,3,1,2,0,3, 2,1,3,2,0,1,0,2,1,3,0,3,
    1,0,1,2,0,2,1,3,1,0,2,3, 1,2,0,2,1,3,1,2,0,1,0,3,
    0,1,2,1,0,1,2,3,2,1,0,1,
    1, 0, 1, 2, 0, 2, 1, 3, 1, 2,
    1, 0, 2, 3, 1, 2, 0, 3, 1, 2
]
# Nominal km/h before a temporary boost.
const SPEEDS = [
    60,61,62,63,64,65,66,67,68,69,70,71, 72,73,74,75,76,77,78,79,80,81,82,83,
    84,85,86,87,88,89,90,91,92,93,94,95, 96,97,98,99,100,101,102,103,104,105,106,107,
    108,109,110,111,112,113,114,115,116,117,118,119,
    120, 120, 120, 120, 120, 120, 120, 120, 120, 120,
    120, 120, 120, 120, 120, 120, 120, 120, 120, 120
]
