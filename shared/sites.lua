-- The storage sites. The key is the start of every unit's number (PB-1, PB-2 ...): never change it, tenants are kept under it.
-- door: x, y and z of the ground. In the city they are doors of the game's cargo warehouses (am_mp_warehouse.c), outside it the doors
-- of its private garages (am_mp_property_ext.c). heading: where the clerk at the door looks, the way the game lets players come out.
-- units: own list of sizes, instead of Config.Units.
Config.Sites = {
    PB = { name = 'Pacific Bait Storage', area = 'Elysian Island', door = vector3(54.19, -2569.25, 5.00), heading = 88.9 },
    FG = { name = 'Foreclosed Garage', area = 'West Vinewood', door = vector3(-424.83, 185.83, 79.78), heading = 178.6, units = { 'small', 'small', 'small', 'medium', 'medium' } },
    XG = { name = 'Xero Gas Factory', area = 'Los Santos Airport', door = vector3(-1042.48, -2023.52, 12.16), heading = 43.6 },
    GW = { name = 'GEE Warehouse', area = 'El Burro Heights', door = vector3(1569.69, -2129.79, 77.34), heading = 105.8 },
    FA = { name = 'Fridgit Annexe', area = 'La Puerta', door = vector3(-528.53, -1784.57, 20.59), heading = 331.6 },
    DB = { name = 'Darnell Bros', area = 'La Mesa', door = vector3(759.57, -909.47, 24.24), heading = 269.6 },
    WF = { name = 'Wholesale Furniture', area = 'Cypress Flats', door = vector3(1037.81, -2173.06, 30.53), heading = 265.7 },
    OP = { name = 'Old Power Station', area = 'Rancho', door = vector3(539.35, -1945.68, 23.98), heading = 302.4 },
    SW = { name = 'Senora Way Storage', area = 'Palmer-Taylor', door = vector3(2461.22, 1589.26, 32.04), heading = 270.4, units = { 'small', 'small', 'medium', 'medium', 'large', 'huge' } },
    HS = { name = 'Harmony Storage', area = 'Harmony', door = vector3(218.07, 2601.82, 44.77), heading = 8.6, units = { 'small', 'small', 'medium', 'medium', 'large', 'huge' } },
    LS = { name = 'Lago Zancudo Storage', area = 'Route 68', door = vector3(-1130.94, 2701.13, 17.80), heading = 153.4, units = { 'small', 'small', 'medium', 'medium', 'large', 'huge' } },
    GO = { name = 'Great Ocean Storage', area = 'North Chumash', door = vector3(-2203.34, 4244.43, 47.33), heading = 37.7, units = { 'small', 'small', 'medium', 'medium', 'large' } },
    PS = { name = 'Paleto Storage', area = 'Paleto Bay', door = vector3(-68.70, 6426.15, 30.44), heading = 42.3 },
}
