import json
from collections import defaultdict, Counter

top_level_counter = Counter()
nested_counters = defaultdict(Counter)
array_fields = Counter()
total_rows = 0

json_lines = []
with open('2015-01-01-15.json', 'r', encoding='utf-8') as f:
    for line in f:
        record = json.loads(line)
        total_rows += 1

        # ---- Top-level keys ----
        for key, value in record.items():
            top_level_counter[key] += 1

            # ---- Nested dictionary ----
            if isinstance(value, dict):
                for nested_key in value.keys():
                    nested_counters[key][nested_key] += 1

            # ---- Array detection ----
            elif isinstance(value, list):
                array_fields[key] += 1

print("\nTop-level key frequency:")
for key, count in top_level_counter.items():
    print(f"{key:20s} {count}/{total_rows}")

print("\nNested dictionary key frequencies:")
for parent_key, counter in nested_counters.items():
    print(f"\nParent key: {parent_key}")
    for nested_key, count in counter.items():
        print(f"  {nested_key:20s} {count}/{top_level_counter[parent_key]}")

print("\nArray fields detected:")
for key, count in array_fields.items():
    print(f"{key:20s} {count}/{total_rows}")
