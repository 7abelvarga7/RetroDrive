extends RefCounted
# In driving order. Each character selects a district. Long straights have
# an intermediate skyline change on the far side of the road.
const KEYS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdef"
const NAMES := [
	["OCEAN DRIVE","ÓCEÁNPART"],["FARMSTEADS","TANYÁK"],["RED BLUFFS","VÖRÖS SZIKLÁK"],["CONTROL TOWER","IRÁNYÍTÓTORONY"],
	["OLD QUARTER","ÓVÁROS"],["HIGH MEADOW","HEGYI RÉT"],["FREIGHT YARD","TEHERTERMINÁL"],["MIDWAY","VIDÁMPARK"],
	["PALM COURT","PÁLMALIGET"],["WIND FARM","SZÉLPARK"],["GRANDSTANDS","LELÁTÓK"],["BOAT BASIN","JACHTKIKÖTŐ"],
	["VINEYARDS","SZŐLŐHEGY"],["FLIGHT LINE","HANGÁROK"],["AQUEDUCT","VÍZVEZETÉK"],["ROCK CUT","SZIKLAFAL"],
	["MARKET GARDENS","KERTÉSZET"],["HILL TOWN","HEGYI VÁROS"],["GRAIN TERMINAL","GABONATÁROLÓ"],["SKI VILLAGE","SÍFALU"],
	["PADDOCK","BOXUTCA"],["OIL FIELD","OLAJMEZŐ"],["RESCUE CAMP","MENTŐÁLLOMÁS"],["THEATRE ROW","SZÍNHÁZNEGYED"],
	["BACKWATER","HOLTÁG"],["RADAR RIDGE","RADARÁLLOMÁS"],["LAVA BEDS","LÁVAMEZŐ"],["CONTAINER PIER","KONTÉNERKIKÖTŐ"],
	["TIMBER CAMP","FAKITERMELÉS"],["LIGHTHOUSE","VILÁGÍTÓTORONY"],["THE NARROWS","SZOROS"],["THE GROVE","LIGET"]]
const JOURNEYS := [
	"AKILdQfEHA","KMBQOfMRBES","KCeVRPaOJCB","KDNJSfNBDUG","KEROMfIEORU",
	"KFcPZTfeWFcT","KbGSLNbDXGE","KHIAXLfHUX","KILdYQfRLAU","KJCVBSeJRMP",
	"UKJfRMOEKDNJU","KVCeaJRSVPCeU","KTfcWPZFTefWK","KJVCeRIdCaVJK","KXbGALSbXGDU",
	"KFOTePZcWfTFRP","KQBSYfMCBQSUK","UKDNJBSKJGUHK","KSCVPaeZCVSGK","UKMREPfOTZcFBJSKU",
	"UKMREOfJSNDKHXU","KVCaJRPSeCVZaVJK","KTWfcPeZTWeFcfTPK","KXEROLAdXHEIRXLUK","KYfQBScYQfBYGSK",
	"UKFRPOeZTcWfJZFK","KVaCJPZaReVCaPSK","KbGLAdINSbXLdHGK","KcfWPTFBcQeScWfPK","UKLdERMPeFZcWBJSfQYLIHXUK"]
const WOOD := [5,15,19,22,28,30,31]
const TOWN := [0,4,8,17,20,23]
const INDUSTRY := [3,6,13,18,21,27]
const CLIFF := [2,15,26,30]
const FIELD := [1,9,12,16]
const WATER := [11,24,29]
# Background buildings change within the district, while its landmarks
# and roadside furniture retain the identity of the area.
const NEIGHBORS := [
	[8,23,11],[12,16,18],[15,26,21],[13,18,6],[17,14,12],[19,28,15],[27,18,3],[8,23,10],
	[0,11,17],[16,18,1],[20,3,8],[29,8,24],[1,17,14],[3,6,9],[17,12,4],[30,22,28],
	[12,1,18],[4,14,1],[6,1,9],[5,22,28],[10,0,3],[18,2,6],[5,19,25],[4,0,7],
	[11,16,1],[22,3,15],[2,30,21],[6,18,11],[5,19,15],[11,8,0],[15,26,2],[5,1,12]]
var regions := PackedInt32Array()
var starts := PackedFloat32Array()

func bake(id: int,total: float,seed_id: int) -> void:
	regions.clear()
	starts.clear()
	var itinerary: String = JOURNEYS[id]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 1771+id+seed_id*711
	var order := PackedInt32Array()
	for letter in itinerary: order.append(KEYS.find(letter))
	if seed_id:
		# Each scenery variation retains the local biome and start precinct.
		for i in range(order.size()-1,1,-1):
			var k := rnd.randi_range(1,i)
			var value := order[k]
			order[k] = order[i]
			order[i] = value
	var distance := 0.0
	for zone in order:
		if regions.size() and regions[-1]==zone: continue
		starts.append(distance)
		regions.append(zone)
		distance += rnd.randf_range(0.74,1.31)
	for i in starts.size(): starts[i] *= total/distance

func section(s: float) -> int:
	return maxi(0,starts.bsearch(s,false)-1)

func at(s: float) -> int:
	return regions[section(s)]
