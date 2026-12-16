import json
import os

INPUT_PATH = "./quran.json"
OUTPUT_PATH = "./quran_with_chars.json"

def main():
    if not os.path.exists(INPUT_PATH):
        print(f"❌ Fichier introuvable : {INPUT_PATH}")
        return

    with open(INPUT_PATH, "r", encoding="utf-8") as f:
        data = json.load(f)

    total_corpus = 0
    for surah in data:
        surah_total = 0
        for verse in surah["verses"]:
            chars = len(verse["text"])
            verse["total_chars"] = chars
            surah_total += chars
        surah["total_chars"] = surah_total
        total_corpus += surah_total
        print(f"Sourate {surah['surah']:3d} — {surah['name']:20s} — {surah_total:6d} caractères")

    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)

    print()
    print(f"✅ Fichier généré : {OUTPUT_PATH}")
    print(f"   Champ 'total_chars' ajouté à chaque verset et à chaque sourate.")
    print(f"   Total du Coran : {total_corpus} caractères.")

if __name__ == "__main__":
    main()