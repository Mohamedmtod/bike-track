import 'package:sqflite/sqflite.dart';

/// Seed dataset for ProBike Gym Module.
/// Populates 18 muscle groups, 126 3D mesh bindings, and core exercise catalog.
class GymSeedData {
  const GymSeedData._();

  static const List<Map<String, String>> muscles = [
    {'id': 'chest', 'name': 'Pectorals (صدر)', 'anatomy_region': 'Chest', 'muscle_group': 'chest'},
    {'id': 'front-shoulders', 'name': 'Anterior Deltoids (كتف أمامي)', 'anatomy_region': 'Shoulder', 'muscle_group': 'front-shoulders'},
    {'id': 'rear-shoulders', 'name': 'Posterior Deltoids (كتف خلفي)', 'anatomy_region': 'Shoulder', 'muscle_group': 'rear-shoulders'},
    {'id': 'biceps', 'name': 'Biceps (بايسبس)', 'anatomy_region': 'Upper Arm', 'muscle_group': 'biceps'},
    {'id': 'triceps', 'name': 'Triceps (ترايسبس)', 'anatomy_region': 'Upper Arm', 'muscle_group': 'triceps'},
    {'id': 'forearms', 'name': 'Forearms (ساعد)', 'anatomy_region': 'Forearm', 'muscle_group': 'forearms'},
    {'id': 'abdominals', 'name': 'Rectus Abdominis (بطن)', 'anatomy_region': 'Core', 'muscle_group': 'abdominals'},
    {'id': 'obliques', 'name': 'External Obliques (خواصر)', 'anatomy_region': 'Core', 'muscle_group': 'obliques'},
    {'id': 'traps', 'name': 'Upper Trapezius (ترابيس علوية)', 'anatomy_region': 'Upper Back', 'muscle_group': 'traps'},
    {'id': 'traps-middle', 'name': 'Middle Trapezius (ترابيس وسطى)', 'anatomy_region': 'Mid Back', 'muscle_group': 'traps-middle'},
    {'id': 'lats', 'name': 'Latissimus Dorsi (مجانس / ظهر)', 'anatomy_region': 'Back', 'muscle_group': 'lats'},
    {'id': 'lowerback', 'name': 'Lower Back (قطنية)', 'anatomy_region': 'Lower Back', 'muscle_group': 'lowerback'},
    {'id': 'glutes', 'name': 'Gluteals (أرداف / جلوتس)', 'anatomy_region': 'Hip', 'muscle_group': 'glutes'},
    {'id': 'quads', 'name': 'Quadriceps (فخذ أمامي)', 'anatomy_region': 'Thigh', 'muscle_group': 'quads'},
    {'id': 'hamstrings', 'name': 'Hamstrings (فخذ خلفي)', 'anatomy_region': 'Thigh', 'muscle_group': 'hamstrings'},
    {'id': 'calves', 'name': 'Calves (سمانة)', 'anatomy_region': 'Lower Leg', 'muscle_group': 'calves'},
    {'id': 'tibialis', 'name': 'Tibialis Anterior (قصبة)', 'anatomy_region': 'Lower Leg', 'muscle_group': 'tibialis'},
    {'id': 'adductors', 'name': 'Hip Adductors (ضامة)', 'anatomy_region': 'Thigh', 'muscle_group': 'adductors'},
  ];

  static const List<Map<String, String>> meshBindings = [
    {'id': 'clavicular-head-of-pectoralis-major-muscle-left', 'muscle_id': 'chest', 'mesh_id': 'region-clavicular-head-of-pectoralis-major-mu-4ddf4239', 'side': 'left'},
    {'id': 'clavicular-head-of-pectoralis-major-muscle-right', 'muscle_id': 'chest', 'mesh_id': 'region-clavicular-head-of-pectoralis-major-mu-043eef59', 'side': 'right'},
    {'id': 'sternocostal-head-of-pectoralis-major-muscle-left', 'muscle_id': 'chest', 'mesh_id': 'region-sternocostal-head-of-pectoralis-major--2efacf88', 'side': 'left'},
    {'id': 'sternocostal-head-of-pectoralis-major-muscle-right', 'muscle_id': 'chest', 'mesh_id': 'region-sternocostal-head-of-pectoralis-major--258b60d7', 'side': 'right'},
    {'id': 'abdominal-part-of-pectoralis-major-muscle-left', 'muscle_id': 'chest', 'mesh_id': 'region-abdominal-part-of-pectoralis-major-mus-1b6d57f3', 'side': 'left'},
    {'id': 'abdominal-part-of-pectoralis-major-muscle-right', 'muscle_id': 'chest', 'mesh_id': 'region-abdominal-part-of-pectoralis-major-mus-4e0dd697', 'side': 'right'},
    {'id': 'anterior-deltoid-left', 'muscle_id': 'front-shoulders', 'mesh_id': 'region-anterior-deltoid-left-5bb3873d', 'side': 'left'},
    {'id': 'anterior-deltoid-right', 'muscle_id': 'front-shoulders', 'mesh_id': 'region-anterior-deltoid-right-c5f1a2a4', 'side': 'right'},
    {'id': 'lateral-deltoid-left', 'muscle_id': 'front-shoulders', 'mesh_id': 'region-lateral-deltoid-left-97d42992', 'side': 'left'},
    {'id': 'lateral-deltoid-right', 'muscle_id': 'front-shoulders', 'mesh_id': 'region-lateral-deltoid-right-7f821f87', 'side': 'right'},
    {'id': 'posterior-deltoid-left', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-posterior-deltoid-left-8f30444d', 'side': 'left'},
    {'id': 'posterior-deltoid-right', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-posterior-deltoid-right-636724e1', 'side': 'right'},
    {'id': 'infraspinatus-muscle-left', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-infraspinatus-muscle-left-8648baa3', 'side': 'left'},
    {'id': 'infraspinatus-muscle-right', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-infraspinatus-muscle-right-5206a4a7', 'side': 'right'},
    {'id': 'teres-major-muscle-left', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-teres-major-muscle-left-981621f2', 'side': 'left'},
    {'id': 'teres-major-muscle-right', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-teres-major-muscle-right-d14e85b5', 'side': 'right'},
    {'id': 'teres-minor-muscle-left', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-teres-minor-muscle-left-9dade503', 'side': 'left'},
    {'id': 'teres-minor-muscle-right', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-teres-minor-muscle-right-e3eab924', 'side': 'right'},
    {'id': 'supraspinatus-muscle-left', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-supraspinatus-muscle-left-fa978064', 'side': 'left'},
    {'id': 'supraspinatus-muscle-right', 'muscle_id': 'rear-shoulders', 'mesh_id': 'region-supraspinatus-muscle-right-a32e866b', 'side': 'right'},
    {'id': 'long-head-of-biceps-brachii-left', 'muscle_id': 'biceps', 'mesh_id': 'region-long-head-of-biceps-brachii-left-2e5c1416', 'side': 'left'},
    {'id': 'long-head-of-biceps-brachii-right', 'muscle_id': 'biceps', 'mesh_id': 'region-long-head-of-biceps-brachii-right-78996728', 'side': 'right'},
    {'id': 'short-head-of-biceps-brachii-left', 'muscle_id': 'biceps', 'mesh_id': 'region-short-head-of-biceps-brachii-left-93d5bf22', 'side': 'left'},
    {'id': 'short-head-of-biceps-brachii-right', 'muscle_id': 'biceps', 'mesh_id': 'region-short-head-of-biceps-brachii-right-1fe1b0b5', 'side': 'right'},
    {'id': 'brachialis-muscle-left', 'muscle_id': 'biceps', 'mesh_id': 'region-brachialis-muscle-left-243778c4', 'side': 'left'},
    {'id': 'brachialis-muscle-right', 'muscle_id': 'biceps', 'mesh_id': 'region-brachialis-muscle-right-a24cc6e0', 'side': 'right'},
    {'id': 'long-head-of-triceps-brachii-left', 'muscle_id': 'triceps', 'mesh_id': 'region-long-head-of-triceps-brachii-left-fda9e46b', 'side': 'left'},
    {'id': 'long-head-of-triceps-brachii-right', 'muscle_id': 'triceps', 'mesh_id': 'region-long-head-of-triceps-brachii-right-5e2039c3', 'side': 'right'},
    {'id': 'lateral-head-of-triceps-brachii-left', 'muscle_id': 'triceps', 'mesh_id': 'region-lateral-head-of-triceps-brachii-left-aa84204d', 'side': 'left'},
    {'id': 'lateral-head-of-triceps-brachii-right', 'muscle_id': 'triceps', 'mesh_id': 'region-lateral-head-of-triceps-brachii-right-2a1c414b', 'side': 'right'},
    {'id': 'medial-head-of-triceps-brachii-left', 'muscle_id': 'triceps', 'mesh_id': 'region-medial-head-of-triceps-brachii-left-f9b553ad', 'side': 'left'},
    {'id': 'medial-head-of-triceps-brachii-right', 'muscle_id': 'triceps', 'mesh_id': 'region-medial-head-of-triceps-brachii-right-28d3a7b8', 'side': 'right'},
    {'id': 'brachioradialis-muscle-left', 'muscle_id': 'forearms', 'mesh_id': 'region-brachioradialis-muscle-left-b773e59f', 'side': 'left'},
    {'id': 'brachioradialis-muscle-right', 'muscle_id': 'forearms', 'mesh_id': 'region-brachioradialis-muscle-right-db0cbc4e', 'side': 'right'},
    {'id': 'extensor-carpi-radialis-longus-left', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-carpi-radialis-longus-left-43000c7f', 'side': 'left'},
    {'id': 'extensor-carpi-radialis-longus-right', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-carpi-radialis-longus-right-e9a6c65c', 'side': 'right'},
    {'id': 'extensor-carpi-radialis-brevis-left', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-carpi-radialis-brevis-left-8ceb0d5b', 'side': 'left'},
    {'id': 'extensor-carpi-radialis-brevis-right', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-carpi-radialis-brevis-right-809d32a7', 'side': 'right'},
    {'id': 'extensor-digitorum-left', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-digitorum-left-3cca9bff', 'side': 'left'},
    {'id': 'extensor-digitorum-right', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-digitorum-right-b2281155', 'side': 'right'},
    {'id': 'extensor-digiti-minimi-left', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-digiti-minimi-left-60f00ec3', 'side': 'left'},
    {'id': 'extensor-digiti-minimi-right', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-digiti-minimi-right-f01f9439', 'side': 'right'},
    {'id': 'humeral-head-of-extensor-carpi-ulnaris-left', 'muscle_id': 'forearms', 'mesh_id': 'region-humeral-head-of-extensor-carpi-ulnaris-5b2e5d4f', 'side': 'left'},
    {'id': 'humeral-head-of-extensor-carpi-ulnaris-right', 'muscle_id': 'forearms', 'mesh_id': 'region-humeral-head-of-extensor-carpi-ulnaris-706a788e', 'side': 'right'},
    {'id': 'ulnar-head-of-extensor-carpi-ulnaris-left', 'muscle_id': 'forearms', 'mesh_id': 'region-ulnar-head-of-extensor-carpi-ulnaris-l-92fafd4b', 'side': 'left'},
    {'id': 'ulnar-head-of-extensor-carpi-ulnaris-right', 'muscle_id': 'forearms', 'mesh_id': 'region-ulnar-head-of-extensor-carpi-ulnaris-r-24ca5fb8', 'side': 'right'},
    {'id': 'humeral-head-of-flexor-carpi-ulnaris-left', 'muscle_id': 'forearms', 'mesh_id': 'region-humeral-head-of-flexor-carpi-ulnaris-l-ac9ce685', 'side': 'left'},
    {'id': 'humeral-head-of-flexor-carpi-ulnaris-right', 'muscle_id': 'forearms', 'mesh_id': 'region-humeral-head-of-flexor-carpi-ulnaris-r-903de789', 'side': 'right'},
    {'id': 'ulnar-head-of-flexor-carpi-ulnaris-left', 'muscle_id': 'forearms', 'mesh_id': 'region-ulnar-head-of-flexor-carpi-ulnaris-lef-9a3f19f9', 'side': 'left'},
    {'id': 'ulnar-head-of-flexor-carpi-ulnaris-right', 'muscle_id': 'forearms', 'mesh_id': 'region-ulnar-head-of-flexor-carpi-ulnaris-rig-a79d5e40', 'side': 'right'},
    {'id': 'flexor-carpi-radialis-left', 'muscle_id': 'forearms', 'mesh_id': 'region-flexor-carpi-radialis-left-8e9106c1', 'side': 'left'},
    {'id': 'flexor-carpi-radialis-right', 'muscle_id': 'forearms', 'mesh_id': 'region-flexor-carpi-radialis-right-c374935d', 'side': 'right'},
    {'id': 'palmaris-longus-muscle-left', 'muscle_id': 'forearms', 'mesh_id': 'region-palmaris-longus-muscle-left-70d4d631', 'side': 'left'},
    {'id': 'palmaris-longus-muscle-right', 'muscle_id': 'forearms', 'mesh_id': 'region-palmaris-longus-muscle-right-63dc76fa', 'side': 'right'},
    {'id': 'superficial-head-of-pronator-teres-left', 'muscle_id': 'forearms', 'mesh_id': 'region-superficial-head-of-pronator-teres-lef-10376306', 'side': 'left'},
    {'id': 'superficial-head-of-pronator-teres-right', 'muscle_id': 'forearms', 'mesh_id': 'region-superficial-head-of-pronator-teres-rig-3d6c5624', 'side': 'right'},
    {'id': 'humero-ulnar-head-of-flexor-digitorum-superficialis-left', 'muscle_id': 'forearms', 'mesh_id': 'region-humero-ulnar-head-of-flexor-digitorum--3ab95ebb', 'side': 'left'},
    {'id': 'humero-ulnar-head-of-flexor-digitorum-superficialis-right', 'muscle_id': 'forearms', 'mesh_id': 'region-humero-ulnar-head-of-flexor-digitorum--2c73119a', 'side': 'right'},
    {'id': 'radial-head-of-flexor-digitorum-superficialis-left', 'muscle_id': 'forearms', 'mesh_id': 'region-radial-head-of-flexor-digitorum-superf-e0640b95', 'side': 'left'},
    {'id': 'radial-head-of-flexor-digitorum-superficialis-right', 'muscle_id': 'forearms', 'mesh_id': 'region-radial-head-of-flexor-digitorum-superf-30c17dcc', 'side': 'right'},
    {'id': 'abductor-pollicis-longus-left', 'muscle_id': 'forearms', 'mesh_id': 'region-abductor-pollicis-longus-left-21e7ae25', 'side': 'left'},
    {'id': 'abductor-pollicis-longus-right', 'muscle_id': 'forearms', 'mesh_id': 'region-abductor-pollicis-longus-right-9197d263', 'side': 'right'},
    {'id': 'extensor-pollicis-brevis-left', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-pollicis-brevis-left-d389d583', 'side': 'left'},
    {'id': 'extensor-pollicis-brevis-right', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-pollicis-brevis-right-65c95af7', 'side': 'right'},
    {'id': 'extensor-pollicis-longus-left', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-pollicis-longus-left-93340632', 'side': 'left'},
    {'id': 'extensor-pollicis-longus-right', 'muscle_id': 'forearms', 'mesh_id': 'region-extensor-pollicis-longus-right-80e376f7', 'side': 'right'},
    {'id': 'rectus-abdominis-muscle-left', 'muscle_id': 'abdominals', 'mesh_id': 'region-rectus-abdominis-muscle-left-ce324c8e', 'side': 'left'},
    {'id': 'rectus-abdominis-muscle-right', 'muscle_id': 'abdominals', 'mesh_id': 'region-rectus-abdominis-muscle-right-42e5d36f', 'side': 'right'},
    {'id': 'external-abdominal-oblique-muscle-left', 'muscle_id': 'obliques', 'mesh_id': 'region-external-abdominal-oblique-muscle-left-dfcc30c2', 'side': 'left'},
    {'id': 'external-abdominal-oblique-muscle-right', 'muscle_id': 'obliques', 'mesh_id': 'region-external-abdominal-oblique-muscle-righ-57af2c2a', 'side': 'right'},
    {'id': 'upper-trapezius-descending-fibres-left', 'muscle_id': 'traps', 'mesh_id': 'region-upper-trapezius-descending-fibres-left-c3270e63', 'side': 'left'},
    {'id': 'upper-trapezius-descending-fibres-right', 'muscle_id': 'traps', 'mesh_id': 'region-upper-trapezius-descending-fibres-righ-cfb15d3b', 'side': 'right'},
    {'id': 'middle-trapezius-transverse-fibres-left', 'muscle_id': 'traps-middle', 'mesh_id': 'region-middle-trapezius-transverse-fibres-lef-b82922f5', 'side': 'left'},
    {'id': 'middle-trapezius-transverse-fibres-right', 'muscle_id': 'traps-middle', 'mesh_id': 'region-middle-trapezius-transverse-fibres-rig-f31a5aab', 'side': 'right'},
    {'id': 'lower-trapezius-ascending-fibres-left', 'muscle_id': 'traps-middle', 'mesh_id': 'region-lower-trapezius-ascending-fibres-left-5202af4a', 'side': 'left'},
    {'id': 'lower-trapezius-ascending-fibres-right', 'muscle_id': 'traps-middle', 'mesh_id': 'region-lower-trapezius-ascending-fibres-right-1f163cd7', 'side': 'right'},
    {'id': 'latissimus-dorsi-muscle-left', 'muscle_id': 'lats', 'mesh_id': 'region-latissimus-dorsi-muscle-left-91802492', 'side': 'left'},
    {'id': 'latissimus-dorsi-muscle-right', 'muscle_id': 'lats', 'mesh_id': 'region-latissimus-dorsi-muscle-right-5a94edc1', 'side': 'right'},
    {'id': 'iliocostalis-lumborum-muscle-left', 'muscle_id': 'lowerback', 'mesh_id': 'region-iliocostalis-lumborum-muscle-left-7d7605e9', 'side': 'left'},
    {'id': 'iliocostalis-lumborum-muscle-right', 'muscle_id': 'lowerback', 'mesh_id': 'region-iliocostalis-lumborum-muscle-right-e1b92458', 'side': 'right'},
    {'id': 'iliocostalis-thoracis-muscle-left', 'muscle_id': 'lowerback', 'mesh_id': 'region-iliocostalis-thoracis-muscle-left-18d72f87', 'side': 'left'},
    {'id': 'iliocostalis-thoracis-muscle-right', 'muscle_id': 'lowerback', 'mesh_id': 'region-iliocostalis-thoracis-muscle-right-4e94930c', 'side': 'right'},
    {'id': 'longissimus-thoracis-muscle-left', 'muscle_id': 'lowerback', 'mesh_id': 'region-longissimus-thoracis-muscle-left-22151542', 'side': 'left'},
    {'id': 'longissimus-thoracis-muscle-right', 'muscle_id': 'lowerback', 'mesh_id': 'region-longissimus-thoracis-muscle-right-1ee9b068', 'side': 'right'},
    {'id': 'spinalis-thoracis-muscle-left', 'muscle_id': 'lowerback', 'mesh_id': 'region-spinalis-thoracis-muscle-left-dc28dcb1', 'side': 'left'},
    {'id': 'spinalis-thoracis-muscle-right', 'muscle_id': 'lowerback', 'mesh_id': 'region-spinalis-thoracis-muscle-right-b1d3c0de', 'side': 'right'},
    {'id': 'gluteus-maximus-muscle-left', 'muscle_id': 'glutes', 'mesh_id': 'region-gluteus-maximus-muscle-left-9560e9f4', 'side': 'left'},
    {'id': 'gluteus-maximus-muscle-right', 'muscle_id': 'glutes', 'mesh_id': 'region-gluteus-maximus-muscle-right-1c507304', 'side': 'right'},
    {'id': 'gluteus-medius-muscle-left', 'muscle_id': 'glutes', 'mesh_id': 'region-gluteus-medius-muscle-left-e50da048', 'side': 'left'},
    {'id': 'gluteus-medius-muscle-right', 'muscle_id': 'glutes', 'mesh_id': 'region-gluteus-medius-muscle-right-ea674bf6', 'side': 'right'},
    {'id': 'tensor-fasciae-latae-left', 'muscle_id': 'glutes', 'mesh_id': 'region-tensor-fasciae-latae-left-27a34a2d', 'side': 'left'},
    {'id': 'tensor-fasciae-latae-right', 'muscle_id': 'glutes', 'mesh_id': 'region-tensor-fasciae-latae-right-61108ff2', 'side': 'right'},
    {'id': 'rectus-femoris-muscle-left', 'muscle_id': 'quads', 'mesh_id': 'region-rectus-femoris-muscle-left-065c286a', 'side': 'left'},
    {'id': 'rectus-femoris-muscle-right', 'muscle_id': 'quads', 'mesh_id': 'region-rectus-femoris-muscle-right-1dce32a8', 'side': 'right'},
    {'id': 'vastus-lateralis-muscle-left', 'muscle_id': 'quads', 'mesh_id': 'region-vastus-lateralis-muscle-left-81043f1e', 'side': 'left'},
    {'id': 'vastus-lateralis-muscle-right', 'muscle_id': 'quads', 'mesh_id': 'region-vastus-lateralis-muscle-right-af9972a3', 'side': 'right'},
    {'id': 'vastus-medialis-muscle-left', 'muscle_id': 'quads', 'mesh_id': 'region-vastus-medialis-muscle-left-05d859a4', 'side': 'left'},
    {'id': 'vastus-medialis-muscle-right', 'muscle_id': 'quads', 'mesh_id': 'region-vastus-medialis-muscle-right-100d6e47', 'side': 'right'},
    {'id': 'vastus-intermedius-muscle-left', 'muscle_id': 'quads', 'mesh_id': 'region-vastus-intermedius-muscle-left-62863f95', 'side': 'left'},
    {'id': 'vastus-intermedius-muscle-right', 'muscle_id': 'quads', 'mesh_id': 'region-vastus-intermedius-muscle-right-161d89f4', 'side': 'right'},
    {'id': 'adductor-longus-left', 'muscle_id': 'adductors', 'mesh_id': 'region-adductor-longus-left-3342fd39', 'side': 'left'},
    {'id': 'adductor-longus-right', 'muscle_id': 'adductors', 'mesh_id': 'region-adductor-longus-right-8439ea81', 'side': 'right'},
    {'id': 'adductor-magnus-left', 'muscle_id': 'adductors', 'mesh_id': 'region-adductor-magnus-left-69a8e090', 'side': 'left'},
    {'id': 'adductor-magnus-right', 'muscle_id': 'adductors', 'mesh_id': 'region-adductor-magnus-right-319da18f', 'side': 'right'},
    {'id': 'gracilis-muscle-left', 'muscle_id': 'adductors', 'mesh_id': 'region-gracilis-muscle-left-a560aa47', 'side': 'left'},
    {'id': 'gracilis-muscle-right', 'muscle_id': 'adductors', 'mesh_id': 'region-gracilis-muscle-right-216a38cd', 'side': 'right'},
    {'id': 'pectineus-muscle-left', 'muscle_id': 'adductors', 'mesh_id': 'region-pectineus-muscle-left-bf285481', 'side': 'left'},
    {'id': 'pectineus-muscle-right', 'muscle_id': 'adductors', 'mesh_id': 'region-pectineus-muscle-right-e488a1b6', 'side': 'right'},
    {'id': 'long-head-of-biceps-femoris-left', 'muscle_id': 'hamstrings', 'mesh_id': 'region-long-head-of-biceps-femoris-left-8132d07a', 'side': 'left'},
    {'id': 'long-head-of-biceps-femoris-right', 'muscle_id': 'hamstrings', 'mesh_id': 'region-long-head-of-biceps-femoris-right-f78f6090', 'side': 'right'},
    {'id': 'short-head-of-biceps-femoris-left', 'muscle_id': 'hamstrings', 'mesh_id': 'region-short-head-of-biceps-femoris-left-fe7df5b1', 'side': 'left'},
    {'id': 'short-head-of-biceps-femoris-right', 'muscle_id': 'hamstrings', 'mesh_id': 'region-short-head-of-biceps-femoris-right-93a81e23', 'side': 'right'},
    {'id': 'semitendinosus-muscle-left', 'muscle_id': 'hamstrings', 'mesh_id': 'region-semitendinosus-muscle-left-e3ad714d', 'side': 'left'},
    {'id': 'semitendinosus-muscle-right', 'muscle_id': 'hamstrings', 'mesh_id': 'region-semitendinosus-muscle-right-709bdb50', 'side': 'right'},
    {'id': 'semimembranosus-muscle-left', 'muscle_id': 'hamstrings', 'mesh_id': 'region-semimembranosus-muscle-left-5335c2c0', 'side': 'left'},
    {'id': 'semimembranosus-muscle-right', 'muscle_id': 'hamstrings', 'mesh_id': 'region-semimembranosus-muscle-right-2d945834', 'side': 'right'},
    {'id': 'tibialis-anterior-muscle-left', 'muscle_id': 'tibialis', 'mesh_id': 'region-tibialis-anterior-muscle-left-d8c425c1', 'side': 'left'},
    {'id': 'tibialis-anterior-muscle-right', 'muscle_id': 'tibialis', 'mesh_id': 'region-tibialis-anterior-muscle-right-1facd411', 'side': 'right'},
    {'id': 'lateral-head-of-gastrocnemius-left', 'muscle_id': 'calves', 'mesh_id': 'region-lateral-head-of-gastrocnemius-left-3e9700bd', 'side': 'left'},
    {'id': 'lateral-head-of-gastrocnemius-right', 'muscle_id': 'calves', 'mesh_id': 'region-lateral-head-of-gastrocnemius-right-4711db30', 'side': 'right'},
    {'id': 'medial-head-of-gastrocnemius-left', 'muscle_id': 'calves', 'mesh_id': 'region-medial-head-of-gastrocnemius-left-0a056f8b', 'side': 'left'},
    {'id': 'medial-head-of-gastrocnemius-right', 'muscle_id': 'calves', 'mesh_id': 'region-medial-head-of-gastrocnemius-right-ffca9071', 'side': 'right'},
    {'id': 'soleus-muscle-left', 'muscle_id': 'calves', 'mesh_id': 'region-soleus-muscle-left-f0ab0de2', 'side': 'left'},
    {'id': 'soleus-muscle-right', 'muscle_id': 'calves', 'mesh_id': 'region-soleus-muscle-right-e246315f', 'side': 'right'},
    {'id': 'achilles-tendon-left', 'muscle_id': 'calves', 'mesh_id': 'region-achilles-tendon-left-dc088623', 'side': 'left'},
    {'id': 'achilles-tendon-right', 'muscle_id': 'calves', 'mesh_id': 'region-achilles-tendon-right-1c81981a', 'side': 'right'},
  ];

  /// IDs of the original 32 predefined exercises (used for migration).
  static const List<String> predefinedExerciseIds = [
    'bench_press', 'incline_db_press', 'cable_chest_fly', 'pushup', 'dips',
    'lat_pulldown', 'seated_cable_row', 'bent_over_row', 'pullup', 'db_shrug',
    'overhead_press', 'lateral_raise', 'face_pull', 'reverse_pec_deck',
    'barbell_curl', 'incline_db_curl', 'hammer_curl', 'tricep_pushdown',
    'skull_crushers', 'overhead_tricep_ext', 'wrist_curl', 'squat',
    'leg_press', 'leg_extension', 'romanian_deadlift', 'lying_leg_curl',
    'standing_calf_raise', 'hip_thrust', 'plank', 'hanging_leg_raise',
    'cable_woodchopper', 'ab_wheel',
  ];

  /// Seeds initial 18 muscle groups and 126 3D mesh bindings if tables are empty.
  /// Predefined exercises are intentionally omitted so users build their own library.
  static Future<void> populate(DatabaseExecutor db) async {
    final muscleCountResult = await db.rawQuery('SELECT COUNT(*) as count FROM MUSCLE');
    final muscleCount = Sqflite.firstIntValue(muscleCountResult) ?? 0;
    if (muscleCount > 0) return; // Already seeded

    final batch = db.batch();

    for (final m in muscles) {
      batch.insert('MUSCLE', m, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    for (final b in meshBindings) {
      batch.insert('MUSCLE_MESH_BINDING', b, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await batch.commit(noResult: true);
  }

  /// Safely cleans up predefined seed exercises during v1 -> v2 migration:
  /// - Archives predefined exercises that have workout history (preserving records).
  /// - Deletes predefined exercises with no historical references.
  /// - Never touches manually created user exercises.
  static Future<void> archiveOrDeletePredefinedExercises(DatabaseExecutor db) async {
    if (predefinedExerciseIds.isEmpty) return;
    final placeholders = List.filled(predefinedExerciseIds.length, '?').join(',');

    // 1. Archive predefined exercises referenced in any session history
    await db.rawUpdate('''
      UPDATE EXERCISE
      SET is_archived = 1
      WHERE id IN ($placeholders)
        AND (
          id IN (SELECT DISTINCT exercise_id FROM SESSION_EXERCISE)
          OR id IN (
            SELECT DISTINCT performed_exercise_id
            FROM SESSION_EXERCISE
            WHERE performed_exercise_id IS NOT NULL
          )
        )
    ''', predefinedExerciseIds);

    // 2. Delete predefined exercises without any workout history
    await db.rawDelete('''
      DELETE FROM EXERCISE
      WHERE id IN ($placeholders)
        AND id NOT IN (SELECT DISTINCT exercise_id FROM SESSION_EXERCISE)
        AND id NOT IN (
          SELECT DISTINCT performed_exercise_id
          FROM SESSION_EXERCISE
          WHERE performed_exercise_id IS NOT NULL
        )
    ''', predefinedExerciseIds);
  }
}