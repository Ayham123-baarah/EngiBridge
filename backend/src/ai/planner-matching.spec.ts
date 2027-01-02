import { describe, it, expect } from 'vitest';
import { estimate } from './planner-cost.js';
import { lookupTerms, plannerHints } from './planner-matching.js';
import { packSize } from './planner-packaging.js';

const requirement = (
  type: string,
  specification = 'Check ratings',
  quantity = 1,
) => ({ type, specification, quantity, purpose: 'Prototype', essential: true });
const product = (name: string) => ({
  kind: 'CATALOG' as const,
  id: name,
  name,
  priceNis: '5.00',
});
const boards = [
  'Arduino Uno R3 (ATmega328P)',
  'Arduino Nano (ATmega328P, CH340)',
  'Arduino Uno R4 WiFi',
].map((name) => ({
  ...product(name),
  category: 'Microcontrollers & Boards',
  subcategory: 'Arduino Boards',
}));
const wires = {
  ...product('20cm Male-to-Male Jumper Wires (10 pcs)'),
  description:
    'Pack of 10 male-to-male jumper wires, approximately 20 cm long.',
};
const resistor = product('10kΩ 1/8W Resistor');

describe('Planner component retrieval', () => {
  it('replays the six reported requirements with representative local names', () => {
    const parts = [
      requirement('Microcontroller Board', 'Arduino-compatible'),
      requirement('Water Level Sensor'),
      requirement('Active Buzzer Module'),
      requirement('Jumper Wires', '20cm', 10),
      requirement('Status LED'),
      requirement('Current-Limiting Resistor'),
    ];
    const result = estimate(
      parts,
      [
        ...boards,
        wires,
        resistor,
        product('ACS712 5A Current Sensor Module'),
        {
          ...product('TM1637 4-Digit 7-Segment Display'),
          subcategory: 'LED Displays',
        },
        product('SSD1306 0.96-inch OLED Display'),
        product('HC-SR04 Ultrasonic Distance Sensor'),
      ],
      150,
    );
    expect(result.components.map((c) => c.status)).toEqual([
      'POSSIBLE',
      'NONE',
      'NONE',
      'POSSIBLE',
      'NONE',
      'POSSIBLE',
    ]);
    expect(result.components[0].product?.name).toMatch(/^Arduino/);
    expect(result.components[3]).toMatchObject({
      packSize: 10,
      purchaseUnits: 1,
      subtotalNis: null,
    });
    expect(result.cost).toMatchObject({
      subtotalNis: null,
      complete: false,
      fitsBudget: null,
    });
    expect(lookupTerms(parts[0])).toContain('arduino');
    expect(plannerHints('لوحة متحكم و حساس مياه')).toContain('arduino');
  });

  it.each([
    ['لوحة متحكم', 'Arduino Uno R3'],
    ['مقاومة تحديد التيار', '330 ohm resistor'],
    ['Buzzer module', 'طنان نشط'],
    ['صفارة', 'Active Buzzer'],
    ['Status LED', '5mm Red LED'],
    ['LED', 'ليد أحمر'],
    ['Water sensor', 'حساس مستوى المياه'],
    ['حساس مياه', 'Water Leak Detector'],
    ['Jumper Wires', 'Dupont leads'],
    ['أسلاك توصيل', 'Male Jumper Wires (10 pcs)'],
    ['Arduino Uno', 'Arduino Uno R3 (ATmega328P)'],
    ['ATmega328P', 'Arduino Nano (ATmega328P, CH340)'],
    ['HC-SR04', 'HC-SR04 Ultrasonic Distance Sensor'],
  ])('retains %s as a possible match for %s', (type, name) => {
    expect(
      estimate([requirement(type)], [product(name)]).components[0],
    ).toMatchObject({ status: 'POSSIBLE', subtotalNis: null });
  });
  it.each([
    ['Water sensor', 'Water Flow Sensor'],
    ['Water Level Sensor', 'Water Temperature Sensor'],
    ['Status LED', 'LED Display'],
    ['LED', 'OLED Screen'],
    ['LED', 'LED driver'],
    ['Active Buzzer Module', 'Passive Buzzer'],
    ['Microcontroller Board', 'Arduino Uno R3 Shield'],
    ['Microcontroller Board', 'USB cable for Arduino Uno'],
    ['Microcontroller Board', 'MB-102 Breadboard'],
    ['Arduino Uno R3', 'Arduino Uno R4 Minima'],
    ['Arduino Nano', 'Arduino Uno R3'],
    ['Current-Limiting Resistor', 'ACS712 Current Sensor Module'],
    ['Buzzer module', 'Relay module'],
    ['Module', 'Bluetooth module'],
    ['Water sensor', 'Soil moisture sensor'],
  ])('rejects %s vs %s', (type, name) => {
    expect(
      estimate([requirement(type)], [product(name)]).components[0].status,
    ).toBe('NONE');
  });
  it('uses corroborated taxonomy and description with opaque board names', () => {
    const row = {
      ...product('AB-500'),
      category: 'Microcontrollers & Boards',
      description: 'Microcontroller development board with USB',
    };
    expect(
      estimate([requirement('Microcontroller Board')], [row]).components[0]
        .status,
    ).toBe('POSSIBLE');
    expect(
      estimate(
        [requirement('Microcontroller Board')],
        [{ ...row, description: 'Plastic case for board' }],
      ).components[0].status,
    ).toBe('NONE');
  });
  it('scores specs, rejects conflicts and uses a verified suggestion only to break ties', () => {
    const board = requirement(
      'Microcontroller Board',
      'Arduino-compatible ATmega328P',
    );
    const nano = boards[1];
    expect(
      estimate([board], boards, undefined, undefined, [nano]).components[0]
        .product?.name,
    ).toBe(nano.name);
    expect(estimate([board], [boards[2]]).components[0].status).toBe('NONE');
    expect(
      estimate(
        [requirement('Microcontroller Board', 'Arduino Uno R3')],
        boards,
        undefined,
        undefined,
        [nano],
      ).components[0].product?.name,
    ).toBe(boards[0].name);
    expect(
      estimate(
        [requirement('Buzzer module', '5V')],
        [
          product('Piezo buzzer'),
          { ...product('Active buzzer'), specifications: ['5V'] },
        ],
      ).components[0].product?.name,
    ).toBe('Active buzzer');
    for (const spec of ['220–330 Ω', '220 ohm', '٣٣٠ أوم']) {
      expect(
        estimate([requirement('Current-limiting resistor', spec)], [resistor])
          .components[0].status,
      ).toBe('NONE');
    }
    expect(
      estimate([requirement('Resistor', '10000 ohm')], [resistor]).components[0]
        .status,
    ).toBe('POSSIBLE');
  });
});

describe('sale quantities', () => {
  it.each([
    [1, 1, '5.00'],
    [10, 1, '5.00'],
    [11, 2, '10.00'],
    [20, 2, '10.00'],
  ])('prices %i individual wires as %i packs', (quantity, units, total) => {
    const result = estimate(
      [requirement('Jumper Wires', '20cm', quantity)],
      [wires],
      11.15,
      [{ ...wires, include: true }],
    );
    expect(result.components[0]).toMatchObject({
      status: 'POSSIBLE',
      packSize: 10,
      purchaseUnits: units,
      subtotalNis: total,
    });
    expect(result.cost).toMatchObject({ subtotalNis: total, fitsBudget: null });
  });
  it('counts listing stock in packs, not individual components', () => {
    const listing = {
      ...wires,
      kind: 'MARKETPLACE' as const,
      quantityAvailable: 1,
    };
    const price = (q: number) =>
      estimate([requirement('Jumper Wires', '20cm', q)], [listing], 20, [
        { ...listing, include: true },
      ]).components[0];
    expect(price(10).subtotalNis).toBe('5.00');
    expect(price(11)).toMatchObject({
      reason: 'INSUFFICIENT_STOCK',
      subtotalNis: null,
    });
  });
  it('uses explicit packaging from names, specifications and descriptions', () => {
    expect(
      packSize({ name: 'أسلاك توصيل', description: 'حزمة من ١٠ قطع' }),
    ).toBe(10);
    expect(packSize({ name: 'LED', specifications: ['Pack of 5'] })).toBe(5);
    expect(
      packSize({
        name: 'Jumper Wires (10 pcs)',
        description: 'Pack listed as 10 jumper wires',
      }),
    ).toBe(10);
    expect(packSize({ name: '10-pack of LEDs' })).toBe(10);
    expect(packSize({ name: 'Arduino Uno R3 (ATmega328P)' })).toBe(1);
    const exact = { ...product('Jumper Wires'), specifications: ['10 pcs'] };
    expect(
      estimate([requirement('Jumper Wires', '20cm', 10)], [exact]).cost
        .subtotalNis,
    ).toBe('5.00');
  });
  it.each([
    'Pack of 20',
    'Pack',
    'Assorted kit',
    '0 pcs',
    'Pack of 10001',
    '2 x 10 pcs',
  ])('excludes unclear or contradictory packaging %s', (description) => {
    const row = { ...wires, description };
    expect(
      estimate([requirement('Jumper Wires')], [row], 20, [
        { ...row, include: true },
      ]).components[0],
    ).toMatchObject({ reason: 'UNKNOWN_PACK', subtotalNis: null });
  });
  it('never prices a plural wire listing with no verified count', () => {
    const line = estimate(
      [requirement('Jumper Wires')],
      [product('Jumper Wires')],
    ).components[0];
    expect(line).toMatchObject({
      status: 'EXACT',
      reason: 'UNKNOWN_PACK',
      subtotalNis: null,
    });
  });
});
