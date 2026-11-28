"""Generate a fake CRM / CPQ (Configure-Price-Quote) dataset as dbt seeds.

The data comes in two extracts (like two daily API pulls):
  - 2026-10-01: first full load
  - 2026-11-01: new records + changes to existing ones
    (accounts move region or segment, prices change, quote status moves on)

This lets the Data Vault satellites show how history is tracked.
Run:  python scripts/generate_data.py
"""
import csv
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(42)
SEEDS = Path(__file__).resolve().parents[1] / "seeds"
LOAD_1 = "2026-10-01 02:00:00"
LOAD_2 = "2026-11-01 02:00:00"

REGIONS = ["EMEA", "NA", "APAC", "LATAM"]
COUNTRIES = {"EMEA": ["IE", "DE", "NL", "FR", "GB"], "NA": ["US", "CA"],
             "APAC": ["IN", "SG", "AU"], "LATAM": ["BR", "MX"]}
SEGMENTS = ["Enterprise", "Mid-Market", "SMB"]
CATEGORIES = {"Indoor Lighting": (40, 400), "Outdoor Lighting": (150, 1200),
              "Smart Controls": (60, 600), "Services": (500, 5000)}
NAMES_A = ["Atlas", "Blue", "Cedar", "Delta", "Emerald", "Falcon", "Granite", "Harbor",
           "Iris", "Juniper", "Kestrel", "Lumen", "Maple", "North", "Orion", "Pioneer"]
NAMES_B = ["Retail", "Logistics", "Health", "Foods", "Energy", "Hotels", "Systems", "Group"]


def write(name, header, rows):
    with open(SEEDS / f"{name}.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    print(f"{name}: {len(rows)} rows")


# ---------- Accounts ----------
accounts = {}
for i in range(1, 61):
    region = random.choice(REGIONS)
    accounts[f"ACC-{i:04d}"] = {
        "name": f"{random.choice(NAMES_A)} {random.choice(NAMES_B)} {i}",
        "region": region,
        "country": random.choice(COUNTRIES[region]),
        "segment": random.choice(SEGMENTS),
    }

acc_rows = []
first_batch = list(accounts)[:50]
for acc_id in first_batch:
    a = accounts[acc_id]
    name = a["name"]
    # Some messy source values that staging has to clean
    if random.random() < 0.1:
        name = f"  {name}  "
    country = a["country"].lower() if random.random() < 0.1 else a["country"]
    acc_rows.append([acc_id, name, a["region"], country, a["segment"], LOAD_1])

# Second extract: 10 changed, 5 unchanged re-sends, 10 brand new
for acc_id in random.sample(first_batch, 10):
    a = accounts[acc_id]
    a["segment"] = random.choice([s for s in SEGMENTS if s != a["segment"]])
    acc_rows.append([acc_id, a["name"], a["region"], a["country"], a["segment"], LOAD_2])
for acc_id in random.sample(first_batch, 5):
    a = accounts[acc_id]
    acc_rows.append([acc_id, a["name"], a["region"], a["country"], a["segment"], LOAD_2])
for acc_id in list(accounts)[50:]:
    a = accounts[acc_id]
    acc_rows.append([acc_id, a["name"], a["region"], a["country"], a["segment"], LOAD_2])

write("raw_accounts", ["account_id", "account_name", "region", "country_code",
                       "segment", "extracted_at"], acc_rows)

# ---------- Products ----------
products = {}
n = 1
for cat, (lo, hi) in CATEGORIES.items():
    for _ in range(6):
        products[f"PRD-{n:03d}"] = {"name": f"{cat.split()[0]} Model {n:03d}",
                                    "category": cat,
                                    "list_price": round(random.uniform(lo, hi), 2)}
        n += 1

prd_rows = [[pid, p["name"], p["category"], p["list_price"], LOAD_1]
            for pid, p in products.items()]
for pid in random.sample(list(products), 6):  # price change in second extract
    products[pid]["list_price"] = round(products[pid]["list_price"] * random.uniform(1.03, 1.12), 2)
    p = products[pid]
    prd_rows.append([pid, p["name"], p["category"], p["list_price"], LOAD_2])
write("raw_products", ["product_id", "product_name", "category", "list_price",
                       "extracted_at"], prd_rows)

# ---------- Quotes and quote lines ----------
quote_rows, line_rows = [], []
quotes = {}


def make_quote(qn, account_pool, start, end, load_ts):
    q_id = f"Q-{qn:05d}"
    created = start + timedelta(days=random.randint(0, (end - start).days))
    status = random.choices(["Draft", "Submitted", "Approved", "Won", "Lost"],
                            weights=[15, 20, 15, 35, 15])[0]
    quotes[q_id] = {"account": random.choice(account_pool), "created": created,
                    "status": status, "currency": "EUR"}
    q = quotes[q_id]
    quote_rows.append([q_id, q["account"], q["created"].isoformat(), q["status"],
                       q["currency"], load_ts])
    for line_no in range(1, random.randint(1, 5) + 1):
        pid = random.choice(list(products))
        # Services are sold in small numbers, hardware in bigger batches
        qty = random.randint(1, 3) if products[pid]["category"] == "Services" else random.randint(1, 50)
        price = products[pid]["list_price"]
        discount = random.choice([0, 0, 0.05, 0.1, 0.15, 0.2])
        line_rows.append([q_id, line_no, pid, qty, price, discount, load_ts])


for qn in range(1, 221):
    make_quote(qn, first_batch, date(2026, 1, 5), date(2026, 9, 30), LOAD_1)

# Second extract: status moves forward for open quotes, plus new quotes
next_status = {"Draft": "Submitted", "Submitted": "Approved", "Approved": "Won"}
for q_id, q in list(quotes.items()):
    if q["status"] in next_status and random.random() < 0.6:
        q["status"] = next_status[q["status"]]
        if q["status"] == "Won" and random.random() < 0.25:
            q["status"] = "Lost"
        quote_rows.append([q_id, q["account"], q["created"].isoformat(), q["status"],
                           q["currency"], LOAD_2])
for qn in range(221, 321):
    make_quote(qn, list(accounts), date(2026, 10, 1), date(2026, 10, 31), LOAD_2)

write("raw_quotes", ["quote_id", "account_id", "created_date", "status", "currency",
                     "extracted_at"], quote_rows)
write("raw_quote_lines", ["quote_id", "line_number", "product_id", "quantity",
                          "unit_price", "discount_pct", "extracted_at"], line_rows)
