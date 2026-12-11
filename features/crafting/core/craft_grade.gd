class_name CraftGrade
## Crafting grades (BLACKSMITHING_DESIGN.md section 4). A grade is an int so it can be compared:
## F < C < B < A < S. NONE marks things that carry no grade (raw ore, coal, bought parts) and
## never limits anything. B is average.

enum { NONE = -1, F = 0, C = 1, B = 2, A = 3, S = 4 }

const LETTERS: PackedStringArray = ["F", "C", "B", "A", "S"]
## The grades an item or implement can have, worst first.
const ITEM_GRADES: Array[int] = [C, B, A, S]


static func letter(grade: int) -> String:
	return LETTERS[grade] if grade >= F and grade <= S else "-"


static func from_letter(text: String) -> int:
	return LETTERS.find(text.strip_edges().to_upper())


## The lower of two grades, where NONE means "no limit".
static func lowest(a: int, b: int) -> int:
	if a == NONE:
		return b
	if b == NONE:
		return a
	return mini(a, b)


static func is_pass(grade: int) -> bool:
	return grade >= C
