import 'models.dart';

// Original sample questions for building and testing the UI. Replaced by the
// real question bank once the API is live.

const sampleChapters = <Chapter>[
  Chapter(id: 'p-kin', subject: Subject.physics, name: 'Motion in a Straight Line', questionCount: 86, attempted: 14, correct: 11),
  Chapter(id: 'p-units', subject: Subject.physics, name: 'Units and Measurements', questionCount: 54, attempted: 8, correct: 7),
  Chapter(id: 'p-cur', subject: Subject.physics, name: 'Current Electricity', questionCount: 112, attempted: 18, correct: 8),
  Chapter(id: 'p-ray', subject: Subject.physics, name: 'Ray Optics', questionCount: 97, attempted: 6, correct: 3),
  Chapter(id: 'p-dual', subject: Subject.physics, name: 'Dual Nature of Radiation and Matter', questionCount: 61),
  Chapter(id: 'p-grav', subject: Subject.physics, name: 'Gravitation', questionCount: 73, attempted: 5, correct: 4),
  Chapter(id: 'c-basic', subject: Subject.chemistry, name: 'Some Basic Concepts of Chemistry', questionCount: 68, attempted: 12, correct: 10),
  Chapter(id: 'c-bond', subject: Subject.chemistry, name: 'Chemical Bonding and Molecular Structure', questionCount: 104, attempted: 16, correct: 9),
  Chapter(id: 'c-period', subject: Subject.chemistry, name: 'Classification of Elements and Periodicity', questionCount: 59, attempted: 4, correct: 4),
  Chapter(id: 'c-eq', subject: Subject.chemistry, name: 'Equilibrium', questionCount: 91, attempted: 9, correct: 4),
  Chapter(id: 'c-org', subject: Subject.chemistry, name: 'Organic Chemistry: Basic Principles', questionCount: 88),
  Chapter(id: 'c-redox', subject: Subject.chemistry, name: 'Redox Reactions', questionCount: 47, attempted: 3, correct: 2),
  Chapter(id: 'b-photo', subject: Subject.botany, name: 'Photosynthesis in Higher Plants', questionCount: 95, attempted: 20, correct: 17),
  Chapter(id: 'b-repro', subject: Subject.botany, name: 'Sexual Reproduction in Flowering Plants', questionCount: 83, attempted: 7, correct: 5),
  Chapter(id: 'b-growth', subject: Subject.botany, name: 'Plant Growth and Development', questionCount: 64, attempted: 6, correct: 2),
  Chapter(id: 'b-cycle', subject: Subject.botany, name: 'Cell Cycle and Cell Division', questionCount: 72, attempted: 10, correct: 8),
  Chapter(id: 'b-inherit', subject: Subject.botany, name: 'Principles of Inheritance and Variation', questionCount: 126),
  Chapter(id: 'b-cell', subject: Subject.botany, name: 'Cell: The Unit of Life', questionCount: 90, attempted: 11, correct: 9),
  Chapter(id: 'z-excr', subject: Subject.zoology, name: 'Excretory Products and their Elimination', questionCount: 78, attempted: 9, correct: 7),
  Chapter(id: 'z-chem', subject: Subject.zoology, name: 'Chemical Coordination and Integration', questionCount: 81, attempted: 8, correct: 3),
  Chapter(id: 'z-neural', subject: Subject.zoology, name: 'Neural Control and Coordination', questionCount: 66, attempted: 4, correct: 3),
  Chapter(id: 'z-body', subject: Subject.zoology, name: 'Body Fluids and Circulation', questionCount: 92, attempted: 10, correct: 6),
  Chapter(id: 'z-breath', subject: Subject.zoology, name: 'Breathing and Exchange of Gases', questionCount: 58, attempted: 6, correct: 5),
  Chapter(id: 'z-repro', subject: Subject.zoology, name: 'Human Reproduction', questionCount: 99, attempted: 12, correct: 10),
  Chapter(id: 'z-health', subject: Subject.zoology, name: 'Human Health and Disease', questionCount: 87),
];

const sampleQuestions = <Question>[
  // Physics
  Question(
    id: 'q1', subject: Subject.physics, chapterId: 'p-kin',
    text: 'A ball is thrown vertically upwards with a speed of 20 m s⁻¹. Taking g = 10 m s⁻², the maximum height it reaches is',
    options: ['10 m', '20 m', '40 m', '80 m'], correct: {1},
    explanation: 'At the highest point v = 0, so h = u²/2g = (20)²/(2 × 10) = 20 m.',
  ),
  Question(
    id: 'q2', subject: Subject.physics, chapterId: 'p-units',
    text: 'The dimensional formula of Planck’s constant is',
    options: ['[ML²T⁻¹]', '[MLT⁻¹]', '[ML²T⁻²]', '[MLT⁻²]'], correct: {0},
    explanation: 'E = hν, so h = E/ν. Energy is [ML²T⁻²] and frequency is [T⁻¹], giving [ML²T⁻¹].',
  ),
  Question(
    id: 'q3', subject: Subject.physics, chapterId: 'p-cur',
    text: 'Two resistors of 6 Ω and 3 Ω are connected in parallel. The equivalent resistance is',
    options: ['9 Ω', '2 Ω', '4.5 Ω', '0.5 Ω'], correct: {1},
    explanation: '1/R = 1/6 + 1/3 = 1/2, so R = 2 Ω. A parallel combination is always smaller than the smallest resistor.',
  ),
  Question(
    id: 'q4', subject: Subject.physics, chapterId: 'p-ray',
    text: 'A concave mirror has a radius of curvature of 30 cm. Its focal length is',
    options: ['60 cm', '30 cm', '15 cm', '7.5 cm'], correct: {2},
    explanation: 'For a spherical mirror f = R/2 = 30/2 = 15 cm.',
  ),
  Question(
    id: 'q5', subject: Subject.physics, chapterId: 'p-dual',
    text: 'The de Broglie wavelength of a particle of momentum p is',
    options: ['h/p', 'hp', 'p/h', 'h/p²'], correct: {0},
    explanation: 'de Broglie proposed λ = h/p for any moving particle.',
  ),
  Question(
    id: 'q6', subject: Subject.physics, chapterId: 'p-cur',
    text: 'A wire of resistance R is stretched to twice its length, its volume remaining constant. Its new resistance is',
    options: ['2R', '4R', 'R/2', 'R/4'], correct: {1},
    explanation: 'With volume fixed, doubling the length halves the area. R = ρl/A, so R becomes 2 × 2 = 4 times.',
  ),
  Question(
    id: 'q7', subject: Subject.physics, chapterId: 'p-units',
    text: 'Which of the following are vector quantities?',
    options: ['Displacement', 'Speed', 'Momentum', 'Work'], correct: {0, 2},
    explanation: 'Displacement and momentum have direction. Speed and work are scalars.',
  ),
  Question(
    id: 'q8', subject: Subject.physics, chapterId: 'p-grav',
    text: 'The escape speed from the surface of the Earth is approximately',
    options: ['7.9 km s⁻¹', '11.2 km s⁻¹', '3.0 km s⁻¹', '42.1 km s⁻¹'], correct: {1},
    explanation: 'vₑ = √(2gR) ≈ √(2 × 9.8 × 6.4 × 10⁶) ≈ 11.2 km s⁻¹. 7.9 km s⁻¹ is the orbital speed close to the surface.',
  ),
  // Chemistry
  Question(
    id: 'q9', subject: Subject.chemistry, chapterId: 'c-basic',
    text: 'The number of moles present in 22 g of CO<sub>2</sub> is',
    options: ['0.25', '0.5', '1', '2'], correct: {1},
    explanation: 'Molar mass of CO₂ = 12 + 2 × 16 = 44 g mol⁻¹. Moles = 22/44 = 0.5.',
  ),
  Question(
    id: 'q10', subject: Subject.chemistry, chapterId: 'c-bond',
    text: 'The hybridisation of each carbon atom in ethyne (C₂H₂) is',
    options: ['sp', 'sp²', 'sp³', 'sp³d'], correct: {0},
    explanation: 'Each carbon forms one σ bond to H and a triple bond (one σ, two π) to the other carbon: two σ bonds means sp.',
  ),
  Question(
    id: 'q11', subject: Subject.chemistry, chapterId: 'c-period',
    text: 'Which of the following elements has the highest electronegativity?',
    options: ['Oxygen', 'Nitrogen', 'Fluorine', 'Chlorine'], correct: {2},
    explanation: 'Fluorine is the most electronegative element (3.98 on the Pauling scale).',
  ),
  Question(
    id: 'q12', subject: Subject.chemistry, chapterId: 'c-eq',
    text: 'The pH of a 0.001 M HCl solution is',
    options: ['1', '2', '3', '11'], correct: {2},
    explanation: 'HCl is a strong acid, so [H<sup>+</sup>] = 10<sup>−3</sup> M and pH = −log(10<sup>−3</sup>) = <b>3</b>.',
  ),
  Question(
    id: 'q13', subject: Subject.chemistry, chapterId: 'c-org',
    text: 'The IUPAC name of CH₃–CH₂–OH is',
    options: ['Methanol', 'Ethanol', 'Ethanal', 'Ethanoic acid'], correct: {1},
    explanation: 'Two carbons (eth-), single bonds (-an-), and an –OH group (-ol): ethanol.',
  ),
  Question(
    id: 'q14', subject: Subject.chemistry, chapterId: 'c-redox',
    text: 'The oxidation state of manganese in KMnO₄ is',
    options: ['+2', '+4', '+6', '+7'], correct: {3},
    explanation: '(+1) + x + 4(−2) = 0 gives x = +7.',
  ),
  Question(
    id: 'q15', subject: Subject.chemistry, chapterId: 'c-org',
    text: 'Which of the following compounds is aromatic?',
    options: ['Cyclohexane', 'Benzene', 'n-Hexane', 'Cyclohexene'], correct: {1},
    explanation: 'Benzene is planar, cyclic and fully conjugated with 6 π electrons (4n + 2, n = 1).',
  ),
  Question(
    id: 'q16', subject: Subject.chemistry, chapterId: 'c-bond',
    text: 'According to VSEPR theory, the shape of the NH₃ molecule is',
    options: ['Trigonal planar', 'Tetrahedral', 'Trigonal pyramidal', 'Bent'], correct: {2},
    explanation: 'Three bond pairs and one lone pair on nitrogen give a trigonal pyramidal shape.',
  ),
  // Botany
  Question(
    id: 'q17', subject: Subject.botany, chapterId: 'b-photo',
    text: 'The light reactions of photosynthesis take place in the',
    options: ['Stroma', 'Thylakoid membranes', 'Cytoplasm', 'Mitochondrial matrix'], correct: {1},
    explanation: 'The photosystems and electron transport chain sit in the thylakoid membranes; the Calvin cycle runs in the stroma.',
  ),
  Question(
    id: 'q18', subject: Subject.botany, chapterId: 'b-repro',
    text: 'In most angiosperms, the endosperm is',
    options: ['Haploid', 'Diploid', 'Triploid', 'Tetraploid'], correct: {2},
    explanation: 'It forms when a male gamete fuses with the two polar nuclei (triple fusion), giving a 3n tissue.',
  ),
  Question(
    id: 'q19', subject: Subject.botany, chapterId: 'b-growth',
    text: 'Which plant hormone mainly promotes cell division?',
    options: ['Auxin', 'Cytokinin', 'Abscisic acid', 'Ethylene'], correct: {1},
    explanation: 'Cytokinins promote cytokinesis and are abundant in regions of rapid cell division.',
  ),
  Question(
    id: 'q20', subject: Subject.botany, chapterId: 'b-photo',
    text: 'The first stable product of CO₂ fixation in C₃ plants is',
    options: ['Oxaloacetic acid', '3-Phosphoglyceric acid', 'Ribulose bisphosphate', 'Glucose'], correct: {1},
    explanation: 'RuBisCO combines CO₂ with RuBP to give two molecules of 3-PGA, a 3-carbon compound, hence “C₃”.',
  ),
  Question(
    id: 'q21', subject: Subject.botany, chapterId: 'b-cycle',
    text: 'Crossing over takes place during which stage of prophase I?',
    options: ['Leptotene', 'Zygotene', 'Pachytene', 'Diplotene'], correct: {2},
    explanation: 'Non-sister chromatids of homologous chromosomes exchange segments during pachytene.',
  ),
  Question(
    id: 'q22', subject: Subject.botany, chapterId: 'b-inherit',
    text: 'The 9 : 3 : 3 : 1 ratio of a dihybrid cross is explained by Mendel’s law of',
    options: ['Dominance', 'Segregation', 'Independent assortment', 'Incomplete dominance'], correct: {2},
    explanation: 'The two gene pairs sort into gametes independently of each other.',
  ),
  Question(
    id: 'q23', subject: Subject.botany, chapterId: 'b-cell',
    text: 'Which of the following are present in a prokaryotic cell?',
    options: ['70S ribosomes', 'Nuclear membrane', 'Cell membrane', 'Mitochondria'], correct: {0, 2},
    explanation: 'Prokaryotes have 70S ribosomes and a cell membrane but no membrane-bound nucleus or organelles.',
  ),
  Question(
    id: 'q24', subject: Subject.botany, chapterId: 'b-cell',
    text: 'Phloem mainly transports',
    options: ['Water', 'Mineral salts', 'Food, mostly as sucrose', 'Only hormones'], correct: {2},
    explanation: 'Phloem carries organic food (mainly sucrose) from source to sink; xylem carries water and minerals.',
  ),
  // Zoology
  Question(
    id: 'q33', subject: Subject.botany, chapterId: 'b-growth',
    text: 'Match List I (plant hormone) with List II (effect) and choose the correct option.<br>'
        '<table><tr><th>List I</th><th>List II</th></tr>'
        '<tr><td>A. Auxin</td><td>I. Closes stomata during water stress</td></tr>'
        '<tr><td>B. Gibberellin</td><td>II. Maintains apical dominance</td></tr>'
        '<tr><td>C. Abscisic acid</td><td>III. Speeds up fruit ripening</td></tr>'
        '<tr><td>D. Ethylene</td><td>IV. Causes bolting in rosette plants</td></tr></table>',
    options: ['A-II, B-IV, C-I, D-III', 'A-IV, B-II, C-I, D-III', 'A-II, B-IV, C-III, D-I', 'A-I, B-III, C-II, D-IV'], correct: {0},
    explanation: 'Auxin from the shoot tip keeps lateral buds dormant (<b>A-II</b>). Gibberellin elongates the stem before flowering (<b>B-IV</b>). '
        'ABA closes stomata in drought (<b>C-I</b>). Ethylene ripens fruit (<b>D-III</b>).',
  ),
  Question(
    id: 'q25', subject: Subject.zoology, chapterId: 'z-excr',
    text: 'The structural and functional unit of the kidney is the',
    options: ['Neuron', 'Nephron', 'Alveolus', 'Villus'], correct: {1},
    explanation: 'Each human kidney has about a million nephrons, which filter blood and form urine.',
  ),
  Question(
    id: 'q26', subject: Subject.zoology, chapterId: 'z-chem',
    text: 'Insulin is secreted by',
    options: ['α-cells of the islets of Langerhans', 'β-cells of the islets of Langerhans', 'δ-cells of the islets of Langerhans', 'Acinar cells of the pancreas'], correct: {1},
    explanation: 'β-cells secrete insulin, α-cells secrete glucagon and δ-cells secrete somatostatin.',
  ),
  Question(
    id: 'q27', subject: Subject.zoology, chapterId: 'z-chem',
    text: 'Which part of the human brain regulates body temperature?',
    options: ['Cerebellum', 'Medulla oblongata', 'Hypothalamus', 'Pons'], correct: {2},
    explanation: 'The hypothalamus acts as the body’s thermostat and also controls hunger and thirst.',
  ),
  Question(
    id: 'q28', subject: Subject.zoology, chapterId: 'z-breath',
    text: 'In human blood, most of the oxygen is carried',
    options: ['Dissolved in plasma', 'Bound to haemoglobin in RBCs', 'Bound to myoglobin', 'As bicarbonate ions'], correct: {1},
    explanation: 'About 97% of O₂ is carried as oxyhaemoglobin; only about 3% is dissolved in plasma.',
  ),
  Question(
    id: 'q29', subject: Subject.zoology, chapterId: 'z-repro',
    text: 'Sperms are produced in the',
    options: ['Epididymis', 'Vas deferens', 'Seminiferous tubules', 'Prostate gland'], correct: {2},
    explanation: 'Spermatogenesis takes place in the seminiferous tubules of the testes; sperms mature in the epididymis.',
  ),
  Question(
    id: 'q30', subject: Subject.zoology, chapterId: 'z-health',
    text: 'Which of the following is an autoimmune disorder?',
    options: ['Rheumatoid arthritis', 'Malaria', 'Typhoid', 'Rickets'], correct: {0},
    explanation: 'In rheumatoid arthritis the immune system attacks the body’s own joint tissue.',
  ),
  Question(
    id: 'q31', subject: Subject.zoology, chapterId: 'z-body',
    text: 'Which of the following white blood cells are granulocytes?',
    options: ['Neutrophils', 'Lymphocytes', 'Eosinophils', 'Monocytes'], correct: {0, 2},
    explanation: 'Neutrophils, eosinophils and basophils have granules in their cytoplasm. Lymphocytes and monocytes are agranulocytes.',
  ),
  Question(
    id: 'q32', subject: Subject.zoology, chapterId: 'z-neural',
    text: 'The resting membrane potential of a typical neuron is about',
    options: ['+70 mV', '−70 mV', '+30 mV', '0 mV'], correct: {1},
    explanation: 'At rest the inside of the axon is negative relative to the outside, at about −70 mV.',
  ),
];
