class_name MockQuiz
extends RefCounted

## Local presentation fixture used while question generation is not connected.
## The upload flow still asks for a file, but the file contents are not read.
const TITLE := "Science basics"
const DEDUPE_KEY := "local-science-demo"

static func questions() -> Array:
	return [
		{
			"q": "What is the basic unit of life?",
			"choices": ["A cell", "An organ", "A tissue", "A molecule"],
			"correct": 0,
			"explanation": "Cells are the smallest units that can carry out all the functions of life.",
			"page": 1,
			"source_quote": "Cells are the basic structural and functional units of living things."
		},
		{
			"q": "Which gas do humans need to breathe?",
			"choices": ["Carbon dioxide", "Oxygen", "Helium", "Hydrogen"],
			"correct": 1,
			"explanation": "The body uses oxygen for cellular respiration to release energy from food.",
			"page": 1,
			"source_quote": "Humans breathe in oxygen, which cells use to release energy."
		},
		{
			"q": "Which organ pumps blood around the body?",
			"choices": ["The lungs", "The liver", "The heart", "The kidneys"],
			"correct": 2,
			"explanation": "The heart is a muscular pump that circulates blood through the body.",
			"page": 2,
			"source_quote": "The heart contracts rhythmically to pump blood through the circulatory system."
		},
		{
			"q": "What force pulls objects toward Earth?",
			"choices": ["Friction", "Magnetism", "Gravity", "Buoyancy"],
			"correct": 2,
			"explanation": "Gravity is the attractive force between masses, including Earth and nearby objects.",
			"page": 2,
			"source_quote": "Gravity pulls objects toward the center of Earth."
		},
		{
			"q": "At what temperature does water freeze at sea level?",
			"choices": ["0°C", "10°C", "32°C", "100°C"],
			"correct": 0,
			"explanation": "Fresh water freezes at 0 degrees Celsius under standard sea-level conditions.",
			"page": 3,
			"source_quote": "At standard pressure, water changes from liquid to solid at 0°C."
		},
		{
			"q": "What does Earth orbit?",
			"choices": ["The Moon", "Mars", "The Sun", "The North Star"],
			"correct": 2,
			"explanation": "Earth travels around the Sun once about every 365 days.",
			"page": 3,
			"source_quote": "Earth orbits the Sun, completing one revolution in about one year."
		},
		{
			"q": "Which part of a plant absorbs most water from the soil?",
			"choices": ["The flowers", "The roots", "The fruit", "The leaves"],
			"correct": 1,
			"explanation": "Root hairs greatly increase the surface area available to absorb water and minerals.",
			"page": 4,
			"source_quote": "Roots anchor plants and absorb water and minerals from the soil."
		},
		{
			"q": "Which state of matter has a fixed shape and a fixed volume?",
			"choices": ["Solid", "Liquid", "Gas", "Plasma"],
			"correct": 0,
			"explanation": "Particles in a solid stay in fixed positions, so the solid keeps its shape and volume.",
			"page": 4,
			"source_quote": "A solid has a definite shape and volume because its particles are closely packed."
		},
		{
			"q": "Which pigment helps plants capture light for photosynthesis?",
			"choices": ["Hemoglobin", "Keratin", "Chlorophyll", "Melanin"],
			"correct": 2,
			"explanation": "Chlorophyll absorbs light energy that plants use to make sugars.",
			"page": 5,
			"source_quote": "Chlorophyll in plant cells absorbs light energy for photosynthesis."
		},
		{
			"q": "Which vitamin can the human body make after sunlight reaches the skin?",
			"choices": ["Vitamin A", "Vitamin B12", "Vitamin C", "Vitamin D"],
			"correct": 3,
			"explanation": "Sunlight helps the skin begin producing vitamin D, which supports healthy bones.",
			"page": 5,
			"source_quote": "Sunlight helps the skin synthesize vitamin D."
		}
	]
