extends RefCounted
## Numeric roster authority; runtime state belongs to scripts/battle.
const DATA := {
  "JIA": {
    "name": "贾苇索",
    "entry_level": 1,
    "base": {
      "hp": 220,
      "mp": 90,
      "attack": 27,
      "armor": 7,
      "speed": 1.82,
      "move": 215,
      "regen": 2.8
    },
    "basic": {
      "id": "JIA_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 112,
      "cooldown": 0.5494505494505494,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 112,
      "poise_damage": 6
    },
    "manual": [
      {
        "id": "jia_sweep",
        "title": "横扫",
        "kind": "NOVA",
        "power": 2.5,
        "reach": 155,
        "cooldown": 2.6,
        "mana_cost": 17,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 590,
        "poise_damage": 19
      },
      {
        "id": "jia_break",
        "title": "破阵",
        "kind": "THRUST",
        "power": 4.5,
        "reach": 245,
        "cooldown": 5.5,
        "mana_cost": 29,
        "unlock_level": 3,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.24
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 215,
        "poise_damage": 88
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "踏锋横月", "kind": "SWEEP", "power": 1.55, "reach": 150,
      "knockback": 490, "poise_damage": 21, "params": {"intro_kind": "crescent"}
    },
    "automatic": [],
    "support": {},
    "owned": {},
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.5
  },
  "M01": {
    "name": "吕布",
    "entry_level": 9,
    "base": {
      "hp": 255,
      "mp": 95,
      "attack": 38,
      "armor": 9,
      "speed": 1.24,
      "move": 210,
      "regen": 2.1
    },
    "basic": {
      "id": "M01_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 155,
      "cooldown": 0.8064516129032259,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "exposed",
          "extra_poise": 24
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 150,
      "poise_damage": 9
    },
    "manual": [
      {
        "id": "M01_cleave",
        "title": "方天破军",
        "kind": "NOVA",
        "power": 5,
        "reach": 240,
        "cooldown": 9,
        "mana_cost": 46,
        "unlock_level": 1,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.32
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 450,
        "poise_damage": 58
      },
      {
        "id": "M01_rally",
        "title": "鬼神降临",
        "kind": "WARD",
        "power": 0,
        "reach": 0,
        "cooldown": 16,
        "mana_cost": 48,
        "unlock_level": 9,
        "mechanic": "rally",
        "params": {
          "duration": 9.0,
          "attack_multiplier": 0.75,
          "speed_multiplier": 0.16
        },
        "target_scope": "self",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "横戟震军",
      "kind": "SWEEP",
      "power": 1.75,
      "reach": 190,
      "knockback": 500,
      "poise_damage": 35,
      "params": {
        "intro_kind": "crescent"
      }
    },
    "automatic": [],
    "support": {
      "id": "M01_support",
      "title": "掠阵横戟",
      "kind": "SWEEP",
      "power": 3.2,
      "reach": 225,
      "cooldown": 8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 215,
      "poise_damage": 19
    },
    "owned": {
      "attack": 0.3
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "M02": {
    "name": "张辽",
    "entry_level": 8,
    "base": {
      "hp": 210,
      "mp": 105,
      "attack": 30,
      "armor": 8,
      "speed": 1.67,
      "move": 230,
      "regen": 2.7
    },
    "basic": {
      "id": "M02_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 155,
      "cooldown": 0.5988023952095809,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "slowed",
          "extra_poise": 20
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 46,
      "poise_damage": 6
    },
    "manual": [
      {
        "id": "M02_dash",
        "title": "破阵突击",
        "kind": "THRUST",
        "power": 3.2,
        "reach": 230,
        "cooldown": 5.5,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "dash",
        "params": {
          "distance": 150
        },
        "target_scope": "active",
        "slow": 0.6,
        "duration": 1.2,
        "magic": false,
        "poise_damage": 32
      },
      {
        "id": "M02_expose",
        "title": "斩将",
        "kind": "THRUST",
        "power": 4,
        "reach": 240,
        "cooldown": 8,
        "mana_cost": 38,
        "unlock_level": 8,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.3,
          "poise_if": "slowed",
          "extra_poise": 28
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "截路追锋",
      "kind": "THRUST",
      "power": 1.18,
      "reach": 225,
      "knockback": 60,
      "poise_damage": 17,
      "slow": 0.48,
      "duration": 2.4,
      "params": {
        "intro_kind": "thrust"
      }
    },
    "automatic": [],
    "support": {
      "id": "M02_support",
      "title": "追锋",
      "kind": "THRUST",
      "power": 2.4,
      "reach": 240,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0.4,
      "duration": 1.2,
      "magic": false,
      "poise_damage": 14
    },
    "owned": {
      "move": 0.3
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "M03": {
    "name": "高顺",
    "entry_level": 8,
    "base": {
      "hp": 275,
      "mp": 115,
      "attack": 22,
      "armor": 17,
      "speed": 1.25,
      "move": 185,
      "regen": 2.8
    },
    "basic": {
      "id": "M03_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 145,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 95,
      "poise_damage": 9
    },
    "manual": [
      {
        "id": "M03_guard",
        "title": "陷阵守御",
        "kind": "WARD",
        "power": 60,
        "reach": 114,
        "cooldown": 7.5,
        "mana_cost": 32,
        "unlock_level": 1,
        "mechanic": "barrier",
        "params": {
          "duration": 6,
          "offset": 80,
          "half_depth": 14,
          "half_width": 114,
          "push": 500
        },
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "M03_field",
        "title": "铁壁冲锋",
        "kind": "THRUST",
        "power": 3.25,
        "reach": 218,
        "cooldown": 6.4,
        "mana_cost": 28,
        "unlock_level": 8,
        "mechanic": "shield_charge",
        "params": {
          "distance": 118,
          "requires_target": false
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 695,
        "poise_damage": 92
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "盾震", "kind": "NOVA", "power": 1.15, "reach": 142,
      "knockback": 560, "poise_damage": 38, "params": {"intro_kind": "shield"}
    },
    "automatic": [],
    "support": {
      "id": "M03_support",
      "title": "陷阵铁壁",
      "kind": "WARD",
      "power": 0,
      "reach": 105,
      "cooldown": 8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "barrier",
      "params": {
        "duration": 4.8,
        "offset": 77,
        "half_depth": 14,
        "half_width": 105,
        "push": 480,
        "support_kind": "barrier"
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "armor": 0.16
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 2.2
  },
  "M04": {
    "name": "陈宫",
    "entry_level": 8,
    "base": {
      "hp": 155,
      "mp": 160,
      "attack": 21,
      "armor": 5,
      "speed": 1.25,
      "move": 195,
      "regen": 4.1
    },
    "basic": {
      "id": "M04_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 480,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "M04_field",
        "title": "扩阵令",
        "kind": "NOVA",
        "power": 0.34,
        "reach": 520,
        "cooldown": 5.8,
        "mana_cost": 27,
        "unlock_level": 1,
        "mechanic": "field",
        "params": {
          "duration": 7,
          "interval": 0.9,
          "radius": 245,
          "cluster": true,
          "pull_speed": 405,
          "mark_multiplier": 0.2,
          "mark_duration": 1.55
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      },
      {
        "id": "M04_bind",
        "title": "锁魂爆阵",
        "kind": "NOVA",
        "power": 2.85,
        "reach": 245,
        "cooldown": 7.0,
        "mana_cost": 34,
        "unlock_level": 8,
        "mechanic": "vortex_detonate",
        "params": {},
        "target_scope": "active",
        "slow": 0.6,
        "duration": 2.5,
        "magic": true,
        "poise_damage": 31
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "八卦摄阵", "kind": "NOVA", "power": 0.5, "reach": 145,
      "magic": true, "mechanic": "expose",
      "params": {"intro_kind": "bagua", "pull_distance": 64, "multiplier": 0.16, "duration": 2.5}
    },
    "automatic": [],
    "support": {
      "id": "M04_support",
      "title": "八卦牵阵",
      "kind": "NOVA",
      "power": 0.18,
      "reach": 515,
      "cooldown": 7.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "field",
      "params": {
        "duration": 4.4,
        "interval": 0.85,
        "radius": 185,
        "cluster": true,
        "requires_target": true,
        "pull_speed": 340,
        "mark_multiplier": 0.16,
        "mark_duration": 1.35,
        "support_kind": "vortex"
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "owned": {
      "regen": 0.12
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "M05": {
    "name": "曹纯",
    "entry_level": 8,
    "base": {
      "hp": 225,
      "mp": 100,
      "attack": 29,
      "armor": 10,
      "speed": 1.48,
      "move": 225,
      "regen": 2.5
    },
    "basic": {
      "id": "M05_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 175,
      "cooldown": 0.6756756756756757,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "clear_radius": 72
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 72,
      "poise_damage": 6
    },
    "manual": [
      {
        "id": "M05_dash",
        "title": "虎豹突贯",
        "kind": "THRUST",
        "power": 3.5,
        "reach": 260,
        "cooldown": 6.5,
        "mana_cost": 32,
        "unlock_level": 1,
        "mechanic": "dash",
        "params": {
          "distance": 160
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 480,
        "poise_damage": 43
      },
      {
        "id": "M05_rally",
        "title": "催阵",
        "kind": "WARD",
        "power": 0,
        "reach": 0,
        "cooldown": 13,
        "mana_cost": 35,
        "unlock_level": 8,
        "mechanic": "rally",
        "params": {
          "duration": 7.5,
          "attack_multiplier": 0.375,
          "speed_multiplier": 0.4
        },
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "虎骑辟道",
      "kind": "THRUST",
      "power": 1.22,
      "reach": 242,
      "knockback": 315,
      "poise_damage": 20,
      "params": {
        "intro_kind": "thrust",
        "clear_radius": 85
      }
    },
    "automatic": [],
    "support": {
      "id": "M05_support",
      "title": "骑军掠阵",
      "kind": "THRUST",
      "power": 2.56,
      "reach": 255,
      "cooldown": 6,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 220
    },
    "owned": {
      "hp": 0.8
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "M06": {
    "name": "曹休",
    "entry_level": 7,
    "base": {
      "hp": 175,
      "mp": 120,
      "attack": 32,
      "armor": 5,
      "speed": 1.25,
      "move": 220,
      "regen": 3
    },
    "basic": {
      "id": "M06_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 570,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "expose": 0.12,
          "duration": 2.2
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "manual": [
      {
        "id": "M06_expose",
        "title": "定点狙击",
        "kind": "PROJECTILE",
        "power": 4.3,
        "reach": 650,
        "cooldown": 8,
        "mana_cost": 35,
        "unlock_level": 1,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.24
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "poise_damage": 34
      },
      {
        "id": "M06_dash",
        "title": "退阵射",
        "kind": "THRUST",
        "power": 2.5,
        "reach": 480,
        "cooldown": 8.5,
        "mana_cost": 30,
        "unlock_level": 7,
        "mechanic": "dash",
        "params": {
          "distance": -120
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 320
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "穿杨定靶",
      "kind": "THRUST",
      "power": 1.25,
      "reach": 480,
      "poise_damage": 14,
      "mechanic": "expose",
      "params": {
        "intro_kind": "arrow",
        "duration": 2.4,
        "multiplier": 0.16
      }
    },
    "automatic": [],
    "support": {
      "id": "M06_support",
      "title": "定射",
      "kind": "PROJECTILE",
      "power": 2.88,
      "reach": 630,
      "cooldown": 7,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "poise_if": "exposed",
        "extra_poise": 21
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "mp": 0.6
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "M07": {
    "name": "臧霸",
    "entry_level": 3,
    "base": {
      "hp": 245,
      "mp": 90,
      "attack": 29,
      "armor": 9,
      "speed": 1.37,
      "move": 205,
      "regen": 2.6
    },
    "basic": {
      "id": "M07_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 145,
      "cooldown": 0.7299270072992701,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "knockback": 230
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 95,
      "poise_damage": 7
    },
    "manual": [
      {
        "id": "M07_sweep",
        "title": "扫寨",
        "kind": "NOVA",
        "power": 3.4,
        "reach": 220,
        "cooldown": 5.8,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 635,
        "poise_damage": 34
      },
      {
        "id": "M07_rally",
        "title": "聚众",
        "kind": "WARD",
        "power": 0,
        "reach": 0,
        "cooldown": 12,
        "mana_cost": 34,
        "unlock_level": 5,
        "mechanic": "rally",
        "params": {
          "duration": 7.5,
          "attack_multiplier": 0.5,
          "speed_multiplier": 0.16
        },
        "target_scope": "self",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "聚寇",
      "kind": "NOVA",
      "power": 0.95,
      "reach": 200,
      "poise_damage": 18,
      "params": {
        "intro_kind": "pull",
        "pull_distance": 68
      }
    },
    "automatic": [],
    "support": {
      "id": "M07_support",
      "title": "清围",
      "kind": "NOVA",
      "power": 2.0,
      "reach": 190,
      "cooldown": 5.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 270
    },
    "owned": {
      "hp": 0.7
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "M08": {
    "name": "侯成",
    "entry_level": 5,
    "base": {
      "hp": 230,
      "mp": 105,
      "attack": 25,
      "armor": 14,
      "speed": 1.24,
      "move": 195,
      "regen": 2.6
    },
    "basic": {
      "id": "M08_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 150,
      "cooldown": 0.8064516129032259,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "shielded",
          "extra_poise": 24
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 75,
      "poise_damage": 8
    },
    "manual": [
      {
        "id": "M08_break",
        "title": "破坚",
        "kind": "THRUST",
        "power": 3,
        "reach": 240,
        "cooldown": 6.2,
        "mana_cost": 28,
        "unlock_level": 1,
        "mechanic": "expose",
        "params": {
          "duration": 5,
          "multiplier": 0.36,
          "poise_if": "shielded",
          "extra_poise": 26
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "M08_guard",
        "title": "固阵",
        "kind": "WARD",
        "power": 44,
        "reach": 0,
        "cooldown": 10,
        "mana_cost": 30,
        "unlock_level": 5,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "列盾当关",
      "kind": "WARD",
      "power": 20,
      "reach": 125,
      "params": {
        "intro_kind": "shield",
        "clear_radius": 86
      }
    },
    "automatic": [],
    "support": {
      "id": "M08_support",
      "title": "破甲援刺",
      "kind": "THRUST",
      "power": 1.6,
      "reach": 205,
      "cooldown": 6,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "expose",
      "params": {
        "duration": 3,
        "multiplier": 0.2
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "armor": 0.12
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "F01": {
    "name": "吕玲绮",
    "entry_level": 9,
    "base": {
      "hp": 190,
      "mp": 110,
      "attack": 34,
      "armor": 5,
      "speed": 1.84,
      "move": 240,
      "regen": 2.6
    },
    "basic": {
      "id": "F01_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 145,
      "cooldown": 0.5434782608695652,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "clear_radius": 84
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 54,
      "poise_damage": 6
    },
    "manual": [
      {
        "id": "F01_dash",
        "title": "绮锋突进",
        "kind": "THRUST",
        "power": 3.6,
        "reach": 245,
        "cooldown": 5.4,
        "mana_cost": 32,
        "unlock_level": 1,
        "mechanic": "dash",
        "params": {
          "distance": 140
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "poise_damage": 40
      },
      {
        "id": "F01_expose",
        "title": "裂阵",
        "kind": "NOVA",
        "power": 4.1,
        "reach": 195,
        "cooldown": 8.8,
        "mana_cost": 38,
        "unlock_level": 9,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.3
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 355
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "飞绮穿阵",
      "kind": "THRUST",
      "power": 1.4,
      "reach": 218,
      "knockback": 140,
      "poise_damage": 22,
      "params": {
        "intro_kind": "thrust",
        "clear_radius": 110
      }
    },
    "automatic": [],
    "support": {
      "id": "F01_support",
      "title": "飞锋援击",
      "kind": "THRUST",
      "power": 2.24,
      "reach": 225,
      "cooldown": 4.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "poise_if": "exposed",
        "extra_poise": 17
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "speed": 0.01
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "F02": {
    "name": "蕾娜",
    "entry_level": 5,
    "base": {
      "hp": 200,
      "mp": 100,
      "attack": 26,
      "armor": 10,
      "speed": 1.56,
      "move": 220,
      "regen": 2.8
    },
    "basic": {
      "id": "F02_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 120,
      "cooldown": 0.641025641025641,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "manual": [
      {
        "id": "F02_guard",
        "title": "守势反击",
        "kind": "WARD",
        "power": 0,
        "reach": 185,
        "cooldown": 4.8,
        "mana_cost": 19,
        "unlock_level": 1,
        "mechanic": "guard",
        "params": {
          "duration": 6,
          "reduction": 0.8,
          "counter_scale": 2.2,
          "charges": 3,
          "radius": 185,
          "clear_radius": 140
        },
        "target_scope": "self",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "F02_riposte",
        "title": "迎锋斩",
        "kind": "THRUST",
        "power": 3.1,
        "reach": 210,
        "cooldown": 4.2,
        "mana_cost": 24,
        "unlock_level": 5,
        "mechanic": "parry_dash",
        "params": {
          "distance": 115,
          "clear_radius": 70,
          "requires_target": false
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "poise_damage": 37
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "拔刃截流", "kind": "NOVA", "power": 1.35, "reach": 128,
      "knockback": 125, "poise_damage": 14,
      "params": {"intro_kind": "draw_slash", "clear_radius": 132}
    },
    "automatic": [],
    "support": {
      "id": "F02_support",
      "title": "截弹护剑",
      "kind": "WARD",
      "power": 0,
      "reach": 115,
      "cooldown": 7.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "projectile_guard",
      "params": {
        "duration": 0.45,
        "charges": 3,
        "radius": 115,
        "counter_scale": 1.18,
        "counter_radius": 180,
        "shield_ratio": 0.16,
        "shield_duration": 2.0
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "armor": 0.14
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "F03": {
    "name": "田秀",
    "entry_level": 3,
    "base": {
      "hp": 145,
      "mp": 145,
      "attack": 11,
      "armor": 3,
      "speed": 1.25,
      "move": 200,
      "regen": 4
    },
    "basic": {
      "id": "F03_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 400,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "physician_heal",
        "title": "回春",
        "kind": "HEAL",
        "power": 90,
        "reach": 150,
        "cooldown": 6.5,
        "mana_cost": 29,
        "unlock_level": 1,
        "mechanic": "party_heal",
        "params": {
          "shield_cap_ratio": 0.35,
          "overheal_ratio": 1.0,
          "cleanse": true
        },
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": true
      },
      {
        "id": "physician_ward",
        "title": "护命",
        "kind": "WARD",
        "power": 95,
        "reach": 0,
        "cooldown": 7.5,
        "mana_cost": 36,
        "unlock_level": 5,
        "mechanic": "",
        "params": {},
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "玉息药波", "kind": "HEAL", "power": 14, "reach": 136,
      "magic": true, "target_scope": "party",
      "params": {"intro_kind": "medicine", "overheal_ratio": 1.0, "shield_cap_ratio": 0.35}
    },
    "automatic": [],
    "support": {
      "id": "physician_support",
      "title": "回生药波",
      "kind": "HEAL",
      "power": 36,
      "reach": 135,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "shield_cap_ratio": 0.35,
        "overheal_ratio": 1.0,
        "support_kind": "healing_wave"
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "owned": {
      "armor": 0.12
    },
    "trait": "rescue",
    "trait_params": {
      "critical_ratio": 0.3,
      "shield_ratio": 0.23,
      "shield_cap_ratio": 0.35,
      "cooldown": 14,
      "radius": 135
    },
    "attack_growth": 1.0
  },
  "F04": {
    "name": "钱绮罗",
    "entry_level": 3,
    "base": {
      "hp": 160,
      "mp": 135,
      "attack": 15,
      "armor": 4,
      "speed": 1.29,
      "move": 210,
      "regen": 3.4
    },
    "basic": {
      "id": "F04_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 390,
      "cooldown": 0.7751937984496123,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "mana": 5,
          "scope": "lowest_mp"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "F04_settle",
        "title": "集中结账",
        "kind": "MANA",
        "power": 0,
        "reach": 0,
        "cooldown": 8,
        "mana_cost": 18,
        "unlock_level": 1,
        "mechanic": "refund_settle",
        "params": {},
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "F04_supply",
        "title": "应急补给",
        "kind": "MANA",
        "power": 40,
        "reach": 0,
        "cooldown": 12,
        "mana_cost": 70,
        "unlock_level": 5,
        "mechanic": "",
        "params": {},
        "target_scope": "lowest_mp",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "碎银护身",
      "kind": "WARD",
      "power": 16,
      "reach": 125,
      "magic": true,
      "target_scope": "lowest_mp",
      "params": {
        "intro_kind": "supply"
      }
    },
    "automatic": [],
    "support": {
      "id": "F04_support",
      "title": "护身碎银",
      "kind": "PROJECTILE",
      "power": 0.88,
      "reach": 410,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "owned": {
      "mp": 0.6
    },
    "trait": "refund",
    "trait_params": {
      "fraction": 0.4,
      "duration": 6,
      "ticks": 3
    },
    "attack_growth": 1.5
  },
  "F05": {
    "name": "祝青蘅",
    "entry_level": 4,
    "base": {
      "hp": 150,
      "mp": 135,
      "attack": 23,
      "armor": 3,
      "speed": 1.23,
      "move": 205,
      "regen": 3.6
    },
    "basic": {
      "id": "F05_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 460,
      "cooldown": 0.8130081300813008,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "cursed",
          "extra_poise": 19
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "F05_curse",
        "title": "青蘅符",
        "kind": "PROJECTILE",
        "power": 1.4,
        "reach": 510,
        "cooldown": 5.5,
        "mana_cost": 26,
        "unlock_level": 1,
        "mechanic": "curse",
        "params": {
          "duration": 6,
          "spread_fraction": 0.35,
          "spread_targets": 2,
          "spread_radius": 180,
          "dot_scale": 1.44
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      },
      {
        "id": "F05_spread",
        "title": "散咒",
        "kind": "NOVA",
        "power": 1.2,
        "reach": 230,
        "cooldown": 8,
        "mana_cost": 34,
        "unlock_level": 4,
        "mechanic": "curse",
        "params": {
          "dot_scale": 0.9,
          "duration": 6,
          "spread_fraction": 0.65,
          "spread_targets": 3,
          "spread_radius": 230
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "青蘅引咒",
      "kind": "NOVA",
      "power": 0.65,
      "reach": 185,
      "poise_damage": 9,
      "magic": true,
      "mechanic": "curse",
      "params": {
        "intro_kind": "curse",
        "dot_scale": 0.55,
        "duration": 4
      }
    },
    "automatic": [],
    "support": {
      "id": "F05_support",
      "title": "缠咒",
      "kind": "PROJECTILE",
      "power": 0.72,
      "reach": 480,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "curse",
      "params": {
        "duration": 4,
        "dot_scale": 0.48,
        "poise_if": "cursed",
        "extra_poise": 10
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "owned": {
      "regen": 0.12
    },
    "trait": "curse",
    "trait_params": {
      "duration": 6,
      "dot_scale": 0.96,
      "interval": 2
    },
    "attack_growth": 3.0
  },
  "F06": {
    "name": "秦雁",
    "entry_level": 5,
    "base": {
      "hp": 165,
      "mp": 110,
      "attack": 25,
      "armor": 4,
      "speed": 1.49,
      "move": 210,
      "regen": 3
    },
    "basic": {
      "id": "F06_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 510,
      "cooldown": 0.6711409395973155,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "ammo": 1
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "manual": [
      {
        "id": "F06_volley",
        "title": "穿云齐射",
        "kind": "THRUST",
        "power": 1.8,
        "reach": 560,
        "cooldown": 10,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "ammo_volley",
        "params": {
          "max_spend": 4,
          "bonus_per_arrow": 0.35,
          "poise_if": "slowed",
          "extra_poise": 26
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "F06_pin",
        "title": "钉阵矢",
        "kind": "THRUST",
        "power": 2.8,
        "reach": 570,
        "cooldown": 8.8,
        "mana_cost": 34,
        "unlock_level": 6,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0.45,
        "duration": 2.5,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "钉影箭",
      "kind": "THRUST",
      "power": 1.02,
      "reach": 440,
      "poise_damage": 16,
      "slow": 0.42,
      "duration": 2.2,
      "params": {
        "intro_kind": "arrow"
      }
    },
    "automatic": [],
    "support": {
      "id": "F06_support",
      "title": "特制箭追射",
      "kind": "PROJECTILE",
      "power": 1.84,
      "reach": 560,
      "cooldown": 2,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "ammo_followup",
      "params": {
        "normal_multiplier": 0.4
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "speed": 0.009
    },
    "trait": "ammo",
    "trait_params": {
      "capacity": 6,
      "initial": 6,
      "refill_interval": 8,
      "refill_amount": 2,
      "cast_refill": 1,
      "followup_interval": 2
    },
    "attack_growth": 3.6
  },
  "F07": {
    "name": "马三娘",
    "entry_level": 3,
    "base": {
      "hp": 175,
      "mp": 95,
      "attack": 31,
      "armor": 2,
      "speed": 1.93,
      "move": 225,
      "regen": 2.2
    },
    "basic": {
      "id": "F07_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 120,
      "cooldown": 0.5181347150259068,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "shield": 8,
          "scope": "self"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 55,
      "poise_damage": 5
    },
    "manual": [
      {
        "id": "bandit_sweep",
        "title": "寨风斩",
        "kind": "NOVA",
        "power": 3,
        "reach": 165,
        "cooldown": 4.6,
        "mana_cost": 28,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 325
      },
      {
        "id": "bandit_thrust",
        "title": "断阵刺",
        "kind": "THRUST",
        "power": 3.2,
        "reach": 230,
        "cooldown": 7.5,
        "mana_cost": 38,
        "unlock_level": 1,
        "mechanic": "shield_strike",
        "params": {
          "shield_max": 30,
          "shield_ratio": 0.025,
          "reach_bonus": 100
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "poise_damage": 42
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "抄寨回风",
      "kind": "SWEEP",
      "power": 1.26,
      "reach": 143,
      "knockback": 210,
      "poise_damage": 14,
      "params": {
        "intro_kind": "draw_slash",
        "clear_radius": 94
      }
    },
    "automatic": [],
    "support": {
      "id": "bandit_support",
      "title": "援斩",
      "kind": "SWEEP",
      "power": 1.76,
      "reach": 150,
      "cooldown": 4,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0.45,
      "duration": 1.5,
      "magic": false
    },
    "owned": {
      "attack": 0.4
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "F08": {
    "name": "陶小满",
    "entry_level": 3,
    "base": {
      "hp": 205,
      "mp": 100,
      "attack": 24,
      "armor": 9,
      "speed": 1.32,
      "move": 195,
      "regen": 2.8
    },
    "basic": {
      "id": "F08_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 125,
      "cooldown": 0.7575757575757576,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 178,
      "poise_damage": 8
    },
    "manual": [
      {
        "id": "F08_temper",
        "title": "炉火淬刃",
        "kind": "WARD",
        "power": 0,
        "reach": 155,
        "cooldown": 5.2,
        "mana_cost": 21,
        "unlock_level": 1,
        "mechanic": "temper",
        "params": {
          "duration": 9.0,
          "reach_bonus": 48,
          "spark_scale": 0.43,
          "splash_radius": 99,
          "knockback_bonus": 105,
          "spark_knockback": 180
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "F08_break",
        "title": "落锤",
        "kind": "NOVA",
        "power": 3.4,
        "reach": 180,
        "cooldown": 5.8,
        "mana_cost": 26,
        "unlock_level": 5,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.24,
          "burst_scale": 0.62,
          "burst_radius": 128,
          "burst_knockback": 210
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 725,
        "poise_damage": 68
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "入炉震锤", "kind": "NOVA", "power": 1.45, "reach": 133,
      "knockback": 330, "poise_damage": 26,
      "params": {"intro_kind": "forge", "burst_scale": 0.38, "burst_radius": 85, "burst_knockback": 125,
        "temper": {"duration": 4.4, "reach_bonus": 38, "spark_scale": 0.36,
          "splash_radius": 92, "knockback_bonus": 84, "spark_knockback": 190}}
    },
    "automatic": [],
    "support": {
      "id": "F08_support",
      "title": "余火淬刃",
      "kind": "WARD",
      "power": 0,
      "reach": 0,
      "cooldown": 8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "temper",
      "params": {
        "duration": 5.0,
        "reach_bonus": 34,
        "spark_scale": 0.36,
        "splash_radius": 92,
        "knockback_bonus": 84,
        "spark_knockback": 190,
        "support_kind": "temper"
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "attack": 0.25
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "F09": {
    "name": "柳晚晴",
    "entry_level": 3,
    "base": {
      "hp": 150,
      "mp": 135,
      "attack": 17,
      "armor": 4,
      "speed": 1.23,
      "move": 210,
      "regen": 3.8
    },
    "basic": {
      "id": "F09_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 420,
      "cooldown": 0.8130081300813008,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "mana": 3,
          "scope": "party"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "F09_extend",
        "title": "续一阕",
        "kind": "WARD",
        "power": 0,
        "reach": 0,
        "cooldown": 8,
        "mana_cost": 26,
        "unlock_level": 1,
        "mechanic": "extend",
        "params": {
          "seconds": 3,
          "max_extension": 4,
          "allowed": [
            "echo",
            "temper"
          ]
        },
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "F09_rally",
        "title": "高歌",
        "kind": "WARD",
        "power": 0,
        "reach": 0,
        "cooldown": 12,
        "mana_cost": 32,
        "unlock_level": 5,
        "mechanic": "rally",
        "params": {
          "duration": 7.5,
          "attack_multiplier": 0.4,
          "speed_multiplier": 0.24
        },
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "起调",
      "kind": "WARD",
      "power": 0,
      "reach": 125,
      "magic": true,
      "mechanic": "rally",
      "target_scope": "party",
      "params": {
        "intro_kind": "supply",
        "duration": 2.5,
        "attack_multiplier": 0,
        "speed_multiplier": 0.18
      }
    },
    "automatic": [],
    "support": {
      "id": "F09_support",
      "title": "轻歌",
      "kind": "WARD",
      "power": 0,
      "reach": 0,
      "cooldown": 8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "extend",
      "params": {
        "seconds": 1.5,
        "max_extension": 4,
        "allowed": [
          "echo",
          "temper"
        ]
      },
      "target_scope": "party",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "mp": 0.5
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 1.5
  },
  "F10": {
    "name": "陆知微",
    "entry_level": 5,
    "base": {
      "hp": 165,
      "mp": 130,
      "attack": 16,
      "armor": 5,
      "speed": 1.31,
      "move": 205,
      "regen": 3.4
    },
    "basic": {
      "id": "F10_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 400,
      "cooldown": 0.7633587786259541,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "shield": 7,
          "scope": "lowest_hp"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "F10_ward",
        "title": "整册护身",
        "kind": "WARD",
        "power": 57.0,
        "reach": 0,
        "cooldown": 9,
        "mana_cost": 24,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "F10_expose",
        "title": "点破",
        "kind": "PROJECTILE",
        "power": 2.4,
        "reach": 460,
        "cooldown": 7.5,
        "mana_cost": 28,
        "unlock_level": 6,
        "mechanic": "expose",
        "params": {
          "duration": 5,
          "multiplier": 0.28
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "护行小札",
      "kind": "WARD",
      "power": 10,
      "reach": 125,
      "magic": true,
      "target_scope": "party",
      "params": {
        "intro_kind": "supply"
      }
    },
    "automatic": [],
    "support": {
      "id": "F10_support",
      "title": "护行符",
      "kind": "WARD",
      "power": 15.3,
      "reach": 0,
      "cooldown": 7,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "regen": 0.1
    },
    "trait": "relay",
    "trait_params": {
      "fraction": 0.35,
      "min_cost": 1
    },
    "attack_growth": 1.8
  },
  "F11": {
    "name": "艾玛",
    "entry_level": 1,
    "base": {
      "hp": 155,
      "mp": 130,
      "attack": 25,
      "armor": 3,
      "speed": 1.43,
      "move": 205,
      "regen": 4.2
    },
    "basic": {
      "id": "F11_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 470,
      "cooldown": 0.6993006993006994,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "slowed",
          "extra_poise": 17
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "emma_frost",
        "title": "霜环",
        "kind": "NOVA",
        "power": 1.8,
        "reach": 190,
        "cooldown": 5.4,
        "mana_cost": 28,
        "unlock_level": 1,
        "mechanic": "echo_record",
        "params": {
          "charges": 2,
          "duration": 12,
          "damage_multiplier": 0.45,
          "slow_multiplier": 0.5
        },
        "target_scope": "active",
        "slow": 0.6,
        "duration": 3,
        "magic": true
      },
      {
        "id": "emma_star",
        "title": "星火",
        "kind": "PROJECTILE",
        "power": 5,
        "reach": 580,
        "cooldown": 8.5,
        "mana_cost": 42,
        "unlock_level": 3,
        "mechanic": "echo_record",
        "params": {
          "charges": 2,
          "duration": 12,
          "damage_multiplier": 0.45,
          "slow_multiplier": 0.5,
          "poise_if": "slowed",
          "extra_poise": 20
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "碎霜",
      "kind": "NOVA",
      "power": 0.92,
      "reach": 169,
      "poise_damage": 12,
      "magic": true,
      "slow": 0.5,
      "duration": 2.5,
      "params": {
        "intro_kind": "frost"
      }
    },
    "automatic": [
      {
        "id": "emma_ice",
        "title": "冰星",
        "kind": "PROJECTILE",
        "power": 1.8,
        "reach": 480,
        "cooldown": 8,
        "mana_cost": 0,
        "unlock_level": 2,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0.3,
        "duration": 1.8,
        "magic": true
      }
    ],
    "support": {
      "id": "emma_support",
      "title": "术法支援",
      "kind": "PROJECTILE",
      "power": 1.28,
      "reach": 500,
      "cooldown": 3.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "owned": {
      "regen": 0.15
    },
    "trait": "echo",
    "trait_params": {
      "charges": 2,
      "duration": 12,
      "damage_multiplier": 0.45,
      "slow_multiplier": 0.5
    },
    "attack_growth": 3.2
  },
  "N01": {
    "name": "乡勇刀手",
    "entry_level": 1,
    "base": {
      "hp": 240,
      "mp": 80,
      "attack": 21,
      "armor": 12,
      "speed": 1.36,
      "move": 190,
      "regen": 2
    },
    "basic": {
      "id": "N01_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 104,
      "cooldown": 0.7352941176470588,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "knockback": 170
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 70,
      "poise_damage": 5
    },
    "manual": [
      {
        "id": "N01_strike",
        "title": "蓄势一击",
        "kind": "SWEEP",
        "power": 3.2,
        "reach": 129,
        "cooldown": 5.2,
        "mana_cost": 24,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 490
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "开路刀",
      "kind": "SWEEP",
      "power": 1.2,
      "reach": 125,
      "knockback": 350,
      "poise_damage": 11,
      "params": {
        "intro_kind": "crescent"
      }
    },
    "automatic": [],
    "support": {
      "id": "militia_support",
      "title": "援斩",
      "kind": "SWEEP",
      "power": 1.28,
      "reach": 135,
      "cooldown": 4,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 165
    },
    "owned": {
      "attack": 0.5
    },
    "trait": "mark",
    "trait_params": {
      "hits": 3,
      "interval": 1
    },
    "attack_growth": 3.0
  },
  "N02": {
    "name": "白门盾卒",
    "entry_level": 5,
    "base": {
      "hp": 250,
      "mp": 90,
      "attack": 18,
      "armor": 15,
      "speed": 1.25,
      "move": 180,
      "regen": 2.3
    },
    "basic": {
      "id": "N02_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 100,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "shield": 6,
          "scope": "lowest_hp"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 85,
      "poise_damage": 5
    },
    "manual": [
      {
        "id": "N02_ward",
        "title": "举盾",
        "kind": "WARD",
        "power": 57.0,
        "reach": 0,
        "cooldown": 7.5,
        "mana_cost": 24,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "self",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "分盾",
      "kind": "WARD",
      "power": 14,
      "reach": 125,
      "target_scope": "lowest_hp",
      "params": {
        "intro_kind": "shield"
      }
    },
    "automatic": [],
    "support": {
      "id": "N02_support",
      "title": "薄盾",
      "kind": "WARD",
      "power": 20.4,
      "reach": 0,
      "cooldown": 4,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "armor": 0.12
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 2.2
  },
  "N03": {
    "name": "陷阵盾卫",
    "entry_level": 8,
    "base": {
      "hp": 290,
      "mp": 95,
      "attack": 17,
      "armor": 19,
      "speed": 1.06,
      "move": 170,
      "regen": 2.1
    },
    "basic": {
      "id": "N03_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 120,
      "cooldown": 0.9433962264150942,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "shielded",
          "extra_poise": 22
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 100,
      "poise_damage": 8
    },
    "manual": [
      {
        "id": "N03_guard",
        "title": "陷阵重盾",
        "kind": "WARD",
        "power": 105.0,
        "reach": 0,
        "cooldown": 12.5,
        "mana_cost": 34,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "self",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "横盾截矢",
      "kind": "WARD",
      "power": 18,
      "reach": 125,
      "params": {
        "intro_kind": "shield",
        "clear_radius": 124
      }
    },
    "automatic": [],
    "support": {
      "id": "N03_support",
      "title": "重盾援护",
      "kind": "WARD",
      "power": 54.4,
      "reach": 0,
      "cooldown": 11,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "hp": 1
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 2.0
  },
  "N04": {
    "name": "乡勇枪手",
    "entry_level": 1,
    "base": {
      "hp": 185,
      "mp": 85,
      "attack": 24,
      "armor": 6,
      "speed": 1.25,
      "move": 205,
      "regen": 2.1
    },
    "basic": {
      "id": "N04_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 165,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "knockback": 140
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 46,
      "poise_damage": 6
    },
    "manual": [
      {
        "id": "N04_strike",
        "title": "蓄势一击",
        "kind": "THRUST",
        "power": 3.2,
        "reach": 190,
        "cooldown": 5,
        "mana_cost": 24,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 535,
        "poise_damage": 36
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "挑阵",
      "kind": "THRUST",
      "power": 1.13,
      "reach": 185,
      "knockback": 325,
      "poise_damage": 15,
      "params": {
        "intro_kind": "thrust"
      }
    },
    "automatic": [],
    "support": {
      "id": "spear_support",
      "title": "援刺",
      "kind": "THRUST",
      "power": 1.92,
      "reach": 210,
      "cooldown": 4.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 130
    },
    "owned": {
      "attack": 0.35
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "N05": {
    "name": "城门戟卒",
    "entry_level": 5,
    "base": {
      "hp": 220,
      "mp": 90,
      "attack": 22,
      "armor": 10,
      "speed": 1.24,
      "move": 195,
      "regen": 2.2
    },
    "basic": {
      "id": "N05_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 145,
      "cooldown": 0.8064516129032259,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "slow": 0.4,
          "duration": 1.8
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "poise_damage": 6
    },
    "manual": [
      {
        "id": "N05_sweep",
        "title": "戟门拦截",
        "kind": "NOVA",
        "power": 2.2,
        "reach": 200,
        "cooldown": 6.5,
        "mana_cost": 26,
        "unlock_level": 1,
        "mechanic": "",
        "params": {
          "poise_if": "slowed",
          "extra_poise": 24
        },
        "target_scope": "active",
        "slow": 0.65,
        "duration": 2,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "戟门钩锁",
      "kind": "NOVA",
      "power": 0.86,
      "reach": 165,
      "poise_damage": 12,
      "slow": 0.5,
      "duration": 2,
      "params": {
        "intro_kind": "pull",
        "pull_distance": 46
      }
    },
    "automatic": [],
    "support": {
      "id": "N05_support",
      "title": "援戟",
      "kind": "SWEEP",
      "power": 1.6,
      "reach": 190,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0.5,
      "duration": 1.5,
      "magic": false
    },
    "owned": {
      "armor": 0.1
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "N06": {
    "name": "陷阵锐卒",
    "entry_level": 8,
    "base": {
      "hp": 225,
      "mp": 90,
      "attack": 26,
      "armor": 9,
      "speed": 1.18,
      "move": 190,
      "regen": 2
    },
    "basic": {
      "id": "N06_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 185,
      "cooldown": 0.8474576271186441,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "exposed",
          "extra_poise": 23
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 58,
      "poise_damage": 7
    },
    "manual": [
      {
        "id": "N06_break",
        "title": "锐卒攻坚",
        "kind": "THRUST",
        "power": 3,
        "reach": 255,
        "cooldown": 6.7,
        "mana_cost": 28,
        "unlock_level": 1,
        "mechanic": "expose",
        "params": {
          "duration": 4,
          "multiplier": 0.32
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "poise_damage": 46
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "锐锋破隙",
      "kind": "THRUST",
      "power": 1.01,
      "reach": 208,
      "knockback": 60,
      "poise_damage": 20,
      "mechanic": "expose",
      "params": {
        "intro_kind": "thrust",
        "duration": 2.8,
        "multiplier": 0.14
      }
    },
    "automatic": [],
    "support": {
      "id": "N06_support",
      "title": "破坚援刺",
      "kind": "THRUST",
      "power": 1.44,
      "reach": 235,
      "cooldown": 6,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "expose",
      "params": {
        "duration": 3,
        "multiplier": 0.2
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "attack": 0.3
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "N07": {
    "name": "猎户弓手",
    "entry_level": 1,
    "base": {
      "hp": 150,
      "mp": 90,
      "attack": 19,
      "armor": 3,
      "speed": 1.75,
      "move": 215,
      "regen": 2.4
    },
    "basic": {
      "id": "N07_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 480,
      "cooldown": 0.5714285714285714,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "slow": 0.34,
          "duration": 1.5
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "manual": [
      {
        "id": "N07_strike",
        "title": "蓄势一击",
        "kind": "PROJECTILE",
        "power": 3.2,
        "reach": 505,
        "cooldown": 5.3,
        "mana_cost": 24,
        "unlock_level": 1,
        "mechanic": "",
        "params": {
          "poise_if": "slowed",
          "extra_poise": 17
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "绊足箭",
      "kind": "THRUST",
      "power": 1.08,
      "reach": 370,
      "poise_damage": 9,
      "slow": 0.42,
      "duration": 1.8,
      "params": {
        "intro_kind": "arrow"
      }
    },
    "automatic": [],
    "support": {
      "id": "bow_support",
      "title": "援射",
      "kind": "PROJECTILE",
      "power": 1.6,
      "reach": 520,
      "cooldown": 3,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "speed": 0.012
    },
    "trait": "mark",
    "trait_params": {
      "hits": 3,
      "interval": 1
    },
    "attack_growth": 3.0
  },
  "N08": {
    "name": "白门弩手",
    "entry_level": 5,
    "base": {
      "hp": 175,
      "mp": 95,
      "attack": 25,
      "armor": 6,
      "speed": 1.1,
      "move": 195,
      "regen": 2.3
    },
    "basic": {
      "id": "N08_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 510,
      "cooldown": 0.9090909090909091,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "knockback": 186,
          "keep_line": true
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "manual": [
      {
        "id": "N08_bolt",
        "title": "贯阵弩",
        "kind": "THRUST",
        "power": 3.4,
        "reach": 580,
        "cooldown": 7.4,
        "mana_cost": 28,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 310,
        "poise_damage": 46
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "贯列弩",
      "kind": "THRUST",
      "power": 1.22,
      "reach": 485,
      "knockback": 202,
      "poise_damage": 20,
      "params": {
        "intro_kind": "arrow"
      }
    },
    "automatic": [],
    "support": {
      "id": "N08_support",
      "title": "贯穿援射",
      "kind": "THRUST",
      "power": 2.4,
      "reach": 570,
      "cooldown": 7,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 120
    },
    "owned": {
      "attack": 0.3
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "N09": {
    "name": "曹军劲弩手",
    "entry_level": 7,
    "base": {
      "hp": 170,
      "mp": 100,
      "attack": 26,
      "armor": 5,
      "speed": 1.42,
      "move": 200,
      "regen": 2.5
    },
    "basic": {
      "id": "N09_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 560,
      "cooldown": 0.7042253521126761,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "expose": 0.1,
          "duration": 2
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "manual": [
      {
        "id": "N09_aim",
        "title": "定敌弩",
        "kind": "PROJECTILE",
        "power": 4,
        "reach": 630,
        "cooldown": 8,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "",
        "params": {
          "poise_if": "exposed",
          "extra_poise": 25
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "压弦",
      "kind": "THRUST",
      "power": 1.32,
      "reach": 515,
      "poise_damage": 28,
      "params": {
        "intro_kind": "arrow"
      }
    },
    "automatic": [],
    "support": {
      "id": "N09_support",
      "title": "连弩援射",
      "kind": "PROJECTILE",
      "power": 1.92,
      "reach": 610,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "mp": 0.5
    },
    "trait": "mark",
    "trait_params": {
      "hits": 4,
      "interval": 2
    },
    "attack_growth": 3.6
  },
  "N10": {
    "name": "并州游骑",
    "entry_level": 8,
    "base": {
      "hp": 195,
      "mp": 90,
      "attack": 22,
      "armor": 7,
      "speed": 1.49,
      "move": 240,
      "regen": 2.1
    },
    "basic": {
      "id": "N10_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 150,
      "cooldown": 0.6711409395973155,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "clear_radius": 69
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 45,
      "poise_damage": 5
    },
    "manual": [
      {
        "id": "N10_dash",
        "title": "游骑突围",
        "kind": "THRUST",
        "power": 2.7,
        "reach": 215,
        "cooldown": 6.5,
        "mana_cost": 25,
        "unlock_level": 1,
        "mechanic": "dash",
        "params": {
          "distance": 150
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false,
        "knockback": 280
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "拨箭突围",
      "kind": "THRUST",
      "power": 1,
      "reach": 174,
      "knockback": 160,
      "poise_damage": 11,
      "params": {
        "intro_kind": "thrust",
        "clear_radius": 95
      }
    },
    "automatic": [],
    "support": {
      "id": "N10_support",
      "title": "冲阵",
      "kind": "THRUST",
      "power": 1.92,
      "reach": 225,
      "cooldown": 5.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 255
    },
    "owned": {
      "move": 0.45
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "N11": {
    "name": "虎豹轻骑",
    "entry_level": 7,
    "base": {
      "hp": 190,
      "mp": 95,
      "attack": 24,
      "armor": 6,
      "speed": 1.66,
      "move": 250,
      "regen": 2.2
    },
    "basic": {
      "id": "N11_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 155,
      "cooldown": 0.6024096385542169,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "slow": 0.35,
          "duration": 1.6
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "poise_damage": 5
    },
    "manual": [
      {
        "id": "N11_dash",
        "title": "轻骑逐敌",
        "kind": "THRUST",
        "power": 2.8,
        "reach": 250,
        "cooldown": 6,
        "mana_cost": 26,
        "unlock_level": 1,
        "mechanic": "dash",
        "params": {
          "distance": 180,
          "poise_if": "slowed",
          "extra_poise": 23
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "追风掠阵",
      "kind": "THRUST",
      "power": 1.02,
      "reach": 213,
      "poise_damage": 10,
      "slow": 0.38,
      "duration": 2.25,
      "params": {
        "intro_kind": "thrust"
      }
    },
    "automatic": [],
    "support": {
      "id": "N11_support",
      "title": "掠锋",
      "kind": "THRUST",
      "power": 1.44,
      "reach": 265,
      "cooldown": 4,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0.3,
      "duration": 1,
      "magic": false
    },
    "owned": {
      "move": 0.35
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "N12": {
    "name": "虎豹重骑",
    "entry_level": 8,
    "base": {
      "hp": 270,
      "mp": 90,
      "attack": 28,
      "armor": 16,
      "speed": 1,
      "move": 185,
      "regen": 2
    },
    "basic": {
      "id": "N12_basic",
      "title": "普攻",
      "kind": "THRUST",
      "power": 1,
      "reach": 195,
      "cooldown": 1.0,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "slowed",
          "extra_poise": 28
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 90,
      "poise_damage": 9
    },
    "manual": [
      {
        "id": "N12_charge",
        "title": "重骑压阵",
        "kind": "THRUST",
        "power": 3.8,
        "reach": 285,
        "cooldown": 10,
        "mana_cost": 32,
        "unlock_level": 1,
        "mechanic": "dash",
        "params": {
          "distance": 110
        },
        "target_scope": "active",
        "slow": 0.65,
        "duration": 2,
        "magic": false,
        "knockback": 525,
        "poise_damage": 54
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "重骑开道",
      "kind": "THRUST",
      "power": 1.35,
      "reach": 234,
      "knockback": 460,
      "poise_damage": 32,
      "params": {
        "intro_kind": "thrust"
      }
    },
    "automatic": [],
    "support": {
      "id": "N12_support",
      "title": "重冲",
      "kind": "THRUST",
      "power": 2.88,
      "reach": 275,
      "cooldown": 8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "active",
      "slow": 0.55,
      "duration": 1.5,
      "magic": false,
      "knockback": 260
    },
    "owned": {
      "armor": 0.12
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.6
  },
  "N13": {
    "name": "游方符师",
    "entry_level": 1,
    "base": {
      "hp": 145,
      "mp": 140,
      "attack": 16,
      "armor": 3,
      "speed": 1.25,
      "move": 200,
      "regen": 5
    },
    "basic": {
      "id": "N13_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 400,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "mana": 6,
          "scope": "lowest_mp"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "N13_strike",
        "title": "蓄势一击",
        "kind": "PROJECTILE",
        "power": 2.8,
        "reach": 460,
        "cooldown": 6,
        "mana_cost": 24,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      },
      {
        "id": "N13_mana",
        "title": "回元符",
        "kind": "MANA",
        "power": 48,
        "reach": 0,
        "cooldown": 11,
        "mana_cost": 85,
        "unlock_level": 4,
        "mechanic": "",
        "params": {},
        "target_scope": "lowest_mp",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "引泉符",
      "kind": "MANA",
      "power": 9,
      "reach": 125,
      "magic": true,
      "target_scope": "lowest_mp",
      "params": {
        "intro_kind": "supply"
      }
    },
    "automatic": [],
    "support": {
      "id": "talisman_support",
      "title": "回元",
      "kind": "MANA",
      "power": 16,
      "reach": 0,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "lowest_mp",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "regen": 0.25
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 1.5
  },
  "N14": {
    "name": "荒祠咒师",
    "entry_level": 4,
    "base": {
      "hp": 145,
      "mp": 125,
      "attack": 20,
      "armor": 3,
      "speed": 1.24,
      "move": 200,
      "regen": 3.5
    },
    "basic": {
      "id": "N14_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 460,
      "cooldown": 0.8064516129032259,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "slow": 0.38,
          "duration": 1.9
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "curse_bind",
        "title": "缚行咒",
        "kind": "NOVA",
        "power": 2,
        "reach": 210,
        "cooldown": 6.7,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "curse",
        "params": {
          "duration": 6,
          "dot_scale": 1.08,
          "poise_if": "cursed",
          "extra_poise": 20
        },
        "target_scope": "active",
        "slow": 0.65,
        "duration": 3.5,
        "magic": true
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "荒祠缚影",
      "kind": "NOVA",
      "power": 0.62,
      "reach": 166,
      "poise_damage": 8,
      "magic": true,
      "slow": 0.36,
      "duration": 2,
      "mechanic": "curse",
      "params": {
        "intro_kind": "curse",
        "dot_scale": 0.4,
        "duration": 4
      }
    },
    "automatic": [],
    "support": {
      "id": "curse_support",
      "title": "缚行咒",
      "kind": "PROJECTILE",
      "power": 1.04,
      "reach": 480,
      "cooldown": 4.5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "curse",
      "params": {
        "duration": 4,
        "dot_scale": 0.4
      },
      "target_scope": "active",
      "slow": 0.4,
      "duration": 2,
      "magic": true
    },
    "owned": {
      "regen": 0.12
    },
    "trait": "curse",
    "trait_params": {
      "duration": 5,
      "dot_scale": 0.5,
      "interval": 2
    },
    "attack_growth": 3.0
  },
  "N15": {
    "name": "曹军祭师",
    "entry_level": 7,
    "base": {
      "hp": 155,
      "mp": 130,
      "attack": 19,
      "armor": 4,
      "speed": 1.18,
      "move": 195,
      "regen": 3.8
    },
    "basic": {
      "id": "N15_basic",
      "title": "普攻",
      "kind": "PROJECTILE",
      "power": 1,
      "reach": 470,
      "cooldown": 0.8474576271186441,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "poise_if": "cursed",
          "extra_poise": 21
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "manual": [
      {
        "id": "N15_curse",
        "title": "祭咒",
        "kind": "PROJECTILE",
        "power": 1.8,
        "reach": 510,
        "cooldown": 6,
        "mana_cost": 26,
        "unlock_level": 1,
        "mechanic": "curse",
        "params": {
          "duration": 5,
          "dot_scale": 1.0
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      },
      {
        "id": "N15_cashout",
        "title": "催咒",
        "kind": "PROJECTILE",
        "power": 2,
        "reach": 530,
        "cooldown": 9,
        "mana_cost": 34,
        "unlock_level": 7,
        "mechanic": "curse_cashout",
        "params": {
          "fraction": 1
        },
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": true
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "催魂幡",
      "kind": "NOVA",
      "power": 0.72,
      "reach": 178,
      "poise_damage": 11,
      "magic": true,
      "mechanic": "curse_cashout",
      "params": {
        "intro_kind": "curse",
        "fraction": 0.35
      }
    },
    "automatic": [],
    "support": {
      "id": "N15_support",
      "title": "弱敌咒",
      "kind": "PROJECTILE",
      "power": 1.04,
      "reach": 520,
      "cooldown": 6,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "expose",
      "params": {
        "duration": 3,
        "multiplier": 0.2
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": true
    },
    "owned": {
      "mp": 0.6
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 3.0
  },
  "N16": {
    "name": "行脚郎中",
    "entry_level": 1,
    "base": {
      "hp": 170,
      "mp": 120,
      "attack": 14,
      "armor": 4,
      "speed": 1.25,
      "move": 200,
      "regen": 3.2
    },
    "basic": {
      "id": "N16_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 95,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "heal": 8,
          "scope": "lowest_hp"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 35
    },
    "manual": [
      {
        "id": "healer_aid",
        "title": "急救",
        "kind": "HEAL",
        "power": 75,
        "reach": 0,
        "cooldown": 9,
        "mana_cost": 32,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "lowest_hp",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "行医施药",
      "kind": "HEAL",
      "power": 15,
      "reach": 125,
      "magic": true,
      "target_scope": "lowest_hp",
      "params": {
        "intro_kind": "medicine",
        "cleanse": true
      }
    },
    "automatic": [],
    "support": {
      "id": "healer_support",
      "title": "敷药",
      "kind": "HEAL",
      "power": 28,
      "reach": 0,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "lowest_hp",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "supply_hp": 0.025
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 1.2
  },
  "N17": {
    "name": "随军伙夫",
    "entry_level": 1,
    "base": {
      "hp": 205,
      "mp": 95,
      "attack": 17,
      "armor": 6,
      "speed": 1.36,
      "move": 205,
      "regen": 2.6
    },
    "basic": {
      "id": "N17_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 100,
      "cooldown": 0.7352941176470588,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "shield": 7,
          "scope": "self"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 58,
      "poise_damage": 4
    },
    "manual": [
      {
        "id": "cook_guard",
        "title": "护身",
        "kind": "WARD",
        "power": 75,
        "reach": 0,
        "cooldown": 9,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "self",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "热汤暖身",
      "kind": "HEAL",
      "power": 9,
      "reach": 125,
      "magic": true,
      "target_scope": "lowest_hp",
      "params": {
        "intro_kind": "medicine",
        "overheal_ratio": 1,
        "shield_cap_ratio": 0.35
      }
    },
    "automatic": [],
    "support": {
      "id": "cook_support",
      "title": "热汤",
      "kind": "HEAL",
      "power": 20,
      "reach": 0,
      "cooldown": 5,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {},
      "target_scope": "lowest_hp",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "supply_mp": 0.04
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 1.5
  },
  "N18": {
    "name": "军需小吏",
    "entry_level": 3,
    "base": {
      "hp": 170,
      "mp": 105,
      "attack": 12,
      "armor": 5,
      "speed": 1.25,
      "move": 200,
      "regen": 3.2
    },
    "basic": {
      "id": "N18_basic",
      "title": "普攻",
      "kind": "SWEEP",
      "power": 1,
      "reach": 100,
      "cooldown": 0.8,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "",
      "params": {
        "finisher": {
          "mana": 2,
          "scope": "party"
        }
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false,
      "knockback": 45
    },
    "manual": [
      {
        "id": "clerk_guard",
        "title": "护身符",
        "kind": "WARD",
        "power": 45,
        "reach": 0,
        "cooldown": 9.5,
        "mana_cost": 30,
        "unlock_level": 1,
        "mechanic": "",
        "params": {},
        "target_scope": "active",
        "slow": 0,
        "duration": 0,
        "magic": false
      },
      {
        "id": "N18_rally",
        "title": "行军令",
        "kind": "WARD",
        "power": 0,
        "reach": 0,
        "cooldown": 12,
        "mana_cost": 28,
        "unlock_level": 5,
        "mechanic": "rally",
        "params": {
          "duration": 6.0,
          "attack_multiplier": 0.25,
          "speed_multiplier": 0.2
        },
        "target_scope": "party",
        "slow": 0,
        "duration": 0,
        "magic": false
      }
    ],
    "basic_hit_mp": 2,
    "intro": {
      "title": "分发军粮",
      "kind": "WARD",
      "power": 7,
      "reach": 125,
      "magic": true,
      "target_scope": "party",
      "params": {
        "intro_kind": "supply"
      }
    },
    "automatic": [],
    "support": {
      "id": "clerk_support",
      "title": "军需援护",
      "kind": "WARD",
      "power": 0,
      "reach": 0,
      "cooldown": 7,
      "mana_cost": 0,
      "unlock_level": 1,
      "mechanic": "rally",
      "params": {
        "duration": 3.0,
        "attack_multiplier": 0.15,
        "speed_multiplier": 0.08
      },
      "target_scope": "active",
      "slow": 0,
      "duration": 0,
      "magic": false
    },
    "owned": {
      "supply_mp": 0.03
    },
    "trait": "",
    "trait_params": {},
    "attack_growth": 1.2
  }
}
