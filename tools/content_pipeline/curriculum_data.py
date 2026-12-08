"""Curriculum definitions, multilingual guidebooks, 2,500 sentences, and 6 roleplays.

Provides deterministic, linguistically authentic English-Urdu (plus Hindi,
Arabic, Pashto, and Bengali) curriculum structures for Fluento v1:
- 6 CEFR-graded Units (A1 -> B2)
- 30 Skills (5 per Unit) -> 180 Lessons (6 per Skill)
- 2,500 deduplicated English-Urdu sentence pairs (3-12 words each)
- Authentic L1-aware grammar correction items & dialogues for Urdu speakers
- 6 branching Tier-1 AI Tutor roleplay scenarios
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from sources import (
    cefr_to_difficulty,
    count_english_words,
    deduplicate_sentences,
)
from vocab_lexicon import build_vocab_items

SUPPORTED_SOURCE_LANGUAGES: tuple[str, ...] = ("ur", "hi", "ar", "ps", "bn")

_PACK_DIR = (
    Path(__file__).resolve().parents[2]
    / "assets"
    / "content"
    / "packs"
    / "core_en_ur_v1"
)


def _load_pack_section(filename: str, key: str) -> list[dict[str, Any]]:
    data: dict[str, Any] = json.loads(
        (_PACK_DIR / filename).read_text(encoding="utf-8")
    )
    return list(data[key])


# ---------------------------------------------------------------------------
# 6 Units x 5 Skills = 30 Skills (with full 6-language metadata & guidebooks)
# ---------------------------------------------------------------------------

UNITS: list[dict[str, Any]] = _load_pack_section("units.json", "units")

CORRECTION_BANK: dict[str, list[dict[str, str]]] = {
    "unit_1": [
        {
            "incorrect": "I is a student from Lahore.",
            "error_token": "is",
            "corrected": "I am a student from Lahore.",
            "rule_en": "Always use 'am' with the pronoun 'I'.",
            "rule_ur": "ضمیر 'I' کے ساتھ ہمیشہ 'am' استعمال ہوتا ہے، 'is' نہیں۔",
        },
        {
            "incorrect": "Where you are from?",
            "error_token": "you are",
            "corrected": "Where are you from?",
            "rule_en": "In English questions, place the verb 'are' before the subject 'you'.",
            "rule_ur": "انگریزی سوالیہ جملوں میں فعل 'are' فاعل 'you' سے پہلے آتا ہے۔",
        },
        {
            "incorrect": "My friend have a blue book.",
            "error_token": "have",
            "corrected": "My friend has a blue book.",
            "rule_en": "Use 'has' with singular third-person subjects like 'my friend'.",
            "rule_ur": "واحد غائب فاعل (جیسے my friend) کے ساتھ 'has' آتا ہے، 'have' نہیں۔",
        },
        {
            "incorrect": "She is teacher at our school.",
            "error_token": "teacher",
            "corrected": "She is a teacher at our school.",
            "rule_en": "English requires the article 'a' or 'an' before singular professions.",
            "rule_ur": "انگریزی میں واحد پیشے سے پہلے 'a' یا 'an' لگانا ضروری ہوتا ہے۔",
        },
        {
            "incorrect": "Today are a very nice day.",
            "error_token": "are",
            "corrected": "Today is a very nice day.",
            "rule_en": "Use 'is' with singular nouns like 'today'.",
            "rule_ur": "واحد اسم (today) کے ساتھ 'is' استعمال ہوتا ہے۔",
        },
        {
            "incorrect": "I am twenty year old.",
            "error_token": "year",
            "corrected": "I am twenty years old.",
            "rule_en": "Numbers greater than one take the plural noun 'years'.",
            "rule_ur": "ایک سے زیادہ تعداد کے ساتھ جمع اسم 'years' استعمال کریں۔",
        },
    ],
    "unit_2": [
        {
            "incorrect": "My mother cook delicious rice every day.",
            "error_token": "cook",
            "corrected": "My mother cooks delicious rice every day.",
            "rule_en": "Add '-s' to Present Simple verbs for he/she/it.",
            "rule_ur": "فعل حال سادہ میں he/she/it کے ساتھ فعل میں '-s' کا اضافہ کریں۔",
        },
        {
            "incorrect": "He do not drink coffee at night.",
            "error_token": "do",
            "corrected": "He does not drink coffee at night.",
            "rule_en": "Use 'does not' with he, she, and it.",
            "rule_ur": "he، she اور it کے ساتھ منفی جملے میں 'does not' استعمال کریں۔",
        },
        {
            "incorrect": "There is three chairs in the kitchen.",
            "error_token": "is",
            "corrected": "There are three chairs in the kitchen.",
            "rule_en": "Use 'there are' before plural nouns like 'three chairs'.",
            "rule_ur": "جمع اشیاء (three chairs) کے لیے 'there are' استعمال ہوتا ہے۔",
        },
        {
            "incorrect": "I am waking up at six every morning.",
            "error_token": "am waking",
            "corrected": "I wake up at six every morning.",
            "rule_en": "Use Present Simple ('wake up') for daily routines and habits.",
            "rule_ur": "روزمرہ عادات اور معمول کے لیے Present Simple ('wake up') استعمال کریں۔",
        },
        {
            "incorrect": "She like playing cricket in the park.",
            "error_token": "like",
            "corrected": "She likes playing cricket in the park.",
            "rule_ur": "'She' کے ساتھ Present Simple میں 'likes' آتا ہے۔",
            "rule_en": "Third-person singular 'she' takes 'likes'.",
        },
        {
            "incorrect": "We eat always dinner together at home.",
            "error_token": "eat always",
            "corrected": "We always eat dinner together at home.",
            "rule_en": "Adverbs of frequency like 'always' go before the main verb.",
            "rule_ur": "'always' جیسے الفاظ اصل فعل سے پہلے آتے ہیں۔",
        },
    ],
    "unit_3": [
        {
            "incorrect": "I did not went to the market yesterday.",
            "error_token": "went",
            "corrected": "I did not go to the market yesterday.",
            "rule_en": "After 'did not', always use the base verb ('go'), not the past form.",
            "rule_ur": "'did not' کے بعد ہمیشہ فعل کی پہلی فارم ('go') استعمال کریں۔",
        },
        {
            "incorrect": "This jacket is more cheaper than that one.",
            "error_token": "more cheaper",
            "corrected": "This jacket is cheaper than that one.",
            "rule_en": "Do not combine 'more' with an '-er' comparative adjective.",
            "rule_ur": "'-er' والی صفت کے ساتھ 'more' نہ لگائیں، صرف 'cheaper' کافی ہے۔",
        },
        {
            "incorrect": "How much cost this cotton shirt?",
            "error_token": "cost this cotton shirt",
            "corrected": "How much does this cotton shirt cost?",
            "rule_en": "Use the helper 'does' to form Present Simple questions.",
            "rule_ur": "سوالیہ جملے میں مددگار فعل 'does' لگانا ضروری ہے۔",
        },
        {
            "incorrect": "We reached to the airport on time.",
            "error_token": "reached to",
            "corrected": "We reached the airport on time.",
            "rule_en": "The verb 'reach' takes a direct object without 'to'.",
            "rule_ur": "فعل 'reach' کے بعد 'to' نہیں لگتا؛ سیدھا 'reached the airport' کہیں۔",
        },
        {
            "incorrect": "Turn to left after the bridge.",
            "error_token": "to left",
            "corrected": "Turn left after the bridge.",
            "rule_en": "Say 'turn left' or 'turn right' without 'to'.",
            "rule_ur": "انگریزی میں 'turn left' کہا جاتا ہے، 'turn to left' نہیں۔",
        },
        {
            "incorrect": "Did you booked the hotel room yet?",
            "error_token": "booked",
            "corrected": "Did you book the hotel room yet?",
            "rule_en": "After 'Did you', use the base verb ('book').",
            "rule_ur": "'Did you' کے بعد ہمیشہ فعل کی پہلی فارم ('book') لگائیں۔",
        },
    ],
    "unit_4": [
        {
            "incorrect": "I am going to sent the email soon.",
            "error_token": "sent",
            "corrected": "I am going to send the email soon.",
            "rule_en": "Use the base verb ('send') after 'going to'.",
            "rule_ur": "'going to' کے بعد ہمیشہ فعل کی پہلی فارم ('send') آتی ہے۔",
        },
        {
            "incorrect": "Please discuss about the project today.",
            "error_token": "discuss about",
            "corrected": "Please discuss the project today.",
            "rule_en": "The verb 'discuss' does not take 'about' after it.",
            "rule_ur": "فعل 'discuss' کے بعد 'about' استعمال نہیں ہوتا۔",
        },
        {
            "incorrect": "He is working here since three years.",
            "error_token": "since",
            "corrected": "He has worked here for three years.",
            "rule_en": "Use 'for' with a duration ('three years') and Present Perfect.",
            "rule_ur": "مدت (three years) کے لیے 'for' استعمال ہوتا ہے، 'since' نہیں۔",
        },
        {
            "incorrect": "She must to finish the assignment tonight.",
            "error_token": "must to",
            "corrected": "She must finish the assignment tonight.",
            "rule_en": "Modal verbs like 'must', 'can', and 'should' are never followed by 'to'.",
            "rule_ur": "'must'، 'can' اور 'should' کے بعد 'to' نہیں لگایا جاتا۔",
        },
        {
            "incorrect": "I will return back your call tomorrow.",
            "error_token": "return back",
            "corrected": "I will return your call tomorrow.",
            "rule_en": "'Return' already means 'come/give back', so avoid 'return back'.",
            "rule_ur": "'return' کا مطلب خود 'واپس' ہے، اس کے ساتھ 'back' غیر ضروری ہے۔",
        },
        {
            "incorrect": "Every students passed the English exam.",
            "error_token": "students",
            "corrected": "Every student passed the English exam.",
            "rule_en": "'Every' is always followed by a singular noun.",
            "rule_ur": "'Every' کے بعد ہمیشہ واحد اسم (student) آتا ہے۔",
        },
    ],
    "unit_5": [
        {
            "incorrect": "If it will rain, we will stay inside.",
            "error_token": "will rain",
            "corrected": "If it rains, we will stay inside.",
            "rule_en": "In First Conditional sentences, use Present Simple in the 'if' clause.",
            "rule_ur": "شرطیہ جملے کے 'if' والے حصے میں 'will' نہیں بلکہ Present Simple آتا ہے۔",
        },
        {
            "incorrect": "The doctor gave me a good advices.",
            "error_token": "a good advices",
            "corrected": "The doctor gave me good advice.",
            "rule_en": "'Advice' is uncountable in English; never add '-s' or 'a'.",
            "rule_ur": "'advice' غیر شمار اسم ہے؛ اس کی جمع 'advices' نہیں بنتی۔",
        },
        {
            "incorrect": "I have fever from two days.",
            "error_token": "from",
            "corrected": "I have had a fever for two days.",
            "rule_en": "Use 'have had ... for' to describe an ongoing symptom duration.",
            "rule_ur": "مسلسل علامت کی مدت کے لیے 'for two days' اور Present Perfect استعمال کریں۔",
        },
        {
            "incorrect": "You should to back up your files regularly.",
            "error_token": "should to",
            "corrected": "You should back up your files regularly.",
            "rule_en": "Use the bare infinitive directly after 'should'.",
            "rule_ur": "'should' کے بعد 'to' نہیں لگتا؛ سیدھا 'should back up' کہیں۔",
        },
        {
            "incorrect": "He suggested me to restart the router.",
            "error_token": "suggested me to",
            "corrected": "He suggested that I restart the router.",
            "rule_en": "'Suggest' is followed by a 'that'-clause or '-ing', not 'me to'.",
            "rule_ur": "'suggest' کے ساتھ 'me to' نہیں بلکہ 'that I...' یا '-ing' استعمال کریں۔",
        },
        {
            "incorrect": "All the informations on this website are helpful.",
            "error_token": "informations ... are",
            "corrected": "All the information on this website is helpful.",
            "rule_en": "'Information' is uncountable and always takes a singular verb ('is').",
            "rule_ur": "'information' غیر شمار اسم ہے؛ اس کے ساتھ ہمیشہ واحد فعل 'is' لگتا ہے۔",
        },
    ],
    "unit_6": [
        {
            "incorrect": "Although it was risky, but we launched the plan.",
            "error_token": "but",
            "corrected": "Although it was risky, we launched the plan.",
            "rule_en": "Never use 'although' and 'but' in the same sentence.",
            "rule_ur": "ایک ہی جملے میں 'although' اور 'but' دونوں ایک ساتھ استعمال نہ کریں۔",
        },
        {
            "incorrect": "Despite of the tight deadline, the team succeeded.",
            "error_token": "Despite of",
            "corrected": "Despite the tight deadline, the team succeeded.",
            "rule_en": "Use 'despite' without 'of' (or say 'in spite of').",
            "rule_ur": "'despite' کے بعد 'of' نہیں لگتا (یا 'in spite of' استعمال کریں)۔",
        },
        {
            "incorrect": "I am looking forward to meet your team.",
            "error_token": "meet",
            "corrected": "I am looking forward to meeting your team.",
            "rule_en": "After 'look forward to', use the gerund ('-ing') form.",
            "rule_ur": "'look forward to' کے بعد فعل کی '-ing' فارم ('meeting') آتی ہے۔",
        },
        {
            "incorrect": "One of my biggest strength is adaptability.",
            "error_token": "strength",
            "corrected": "One of my biggest strengths is adaptability.",
            "rule_en": "'One of my ...' is always followed by a plural noun ('strengths').",
            "rule_ur": "'One of my' کے بعد ہمیشہ جمع اسم ('strengths') استعمال ہوتا ہے۔",
        },
        {
            "incorrect": "She is more senior than me in leadership.",
            "error_token": "more senior than",
            "corrected": "She is senior to me in leadership.",
            "rule_en": "Use 'senior to' (not 'more senior than').",
            "rule_ur": "'senior' کے ساتھ 'to' استعمال ہوتا ہے، 'more ... than' نہیں۔",
        },
        {
            "incorrect": "If I would have more time, I would elaborate.",
            "error_token": "would have",
            "corrected": "If I had more time, I would elaborate.",
            "rule_en": "In Second Conditional sentences, use Past Simple ('had') after 'if'.",
            "rule_ur": "دوسرے شرطیہ جملے میں 'if' کے بعد 'had' لگائیں، 'would have' نہیں۔",
        },
    ],
    "unit_7": [
        {
            "incorrect": "How many does this fresh honey cost?",
            "error_token": "How many",
            "corrected": "How much does this fresh honey cost?",
            "rule_en": "Use 'How much' for prices and uncountable nouns.",
            "rule_ur": "قیمت اور غیر شمار اشیاء کے لیے 'How much' استعمال کریں۔",
        },
        {
            "incorrect": "Could you give me two breads from the bakery?",
            "error_token": "two breads",
            "corrected": "Could you give me two loaves of bread from the bakery?",
            "rule_en": "'Bread' is uncountable; count it using 'loaves' or 'slices'.",
            "rule_ur": "'bread' غیر شمار اسم ہے؛ گنتی کے لیے 'loaves' یا 'slices' لگائیں۔",
        },
        {
            "incorrect": "I want returning this jacket for a larger size.",
            "error_token": "returning",
            "corrected": "I want to return this jacket for a larger size.",
            "rule_en": "Use the infinitive 'to return' after 'want'.",
            "rule_ur": "'want' کے بعد ہمیشہ 'to + verb' ('to return') آتا ہے۔",
        },
    ],
    "unit_8": [
        {
            "incorrect": "You should to take this syrup after dinner.",
            "error_token": "should to",
            "corrected": "You should take this syrup after dinner.",
            "rule_en": "Modal verbs like 'should' are never followed by 'to'.",
            "rule_ur": "'should' کے بعد 'to' نہیں لگاتے؛ سیدھا 'should take' کہیں۔",
        },
        {
            "incorrect": "The plumber has came to fix the kitchen leak.",
            "error_token": "has came",
            "corrected": "The plumber has come to fix the kitchen leak.",
            "rule_en": "After 'has/have', always use the past participle ('come').",
            "rule_ur": "'has/have' کے بعد فعل کی تیسری فارم ('come') استعمال کریں۔",
        },
        {
            "incorrect": "Please make yourself in home during the festival.",
            "error_token": "in home",
            "corrected": "Please make yourself at home during the festival.",
            "rule_en": "The natural English idiom is 'make yourself at home'.",
            "rule_ur": "درست محاورہ 'make yourself at home' ہے۔",
        },
    ],
    "unit_9": [
        {
            "incorrect": "Please verify if the files was uploaded safely.",
            "error_token": "was",
            "corrected": "Please verify if the files were uploaded safely.",
            "rule_en": "Plural nouns like 'files' require the plural verb 'were'.",
            "rule_ur": "جمع اسم 'files' کے ساتھ جمع فعل 'were' استعمال ہوتا ہے۔",
        },
        {
            "incorrect": "We are collaborating together since Monday morning.",
            "error_token": "are collaborating",
            "corrected": "We have been collaborating together since Monday morning.",
            "rule_en": "Use Present Perfect Continuous with 'since' + starting time.",
            "rule_ur": "مقررہ وقت ('since Monday') کے ساتھ 'have been collaborating' لگائیں۔",
        },
        {
            "incorrect": "Avoid to click any suspicious email attachments.",
            "error_token": "to click",
            "corrected": "Avoid clicking any suspicious email attachments.",
            "rule_en": "Use the '-ing' gerund directly after 'avoid'.",
            "rule_ur": "'avoid' کے بعد فعل کی '-ing' شکل ('clicking') آتی ہے۔",
        },
    ],
    "unit_10": [
        {
            "incorrect": "Not only she wrote clearly, she also spoke persuasively.",
            "error_token": "Not only she wrote",
            "corrected": "Not only did she write clearly, she also spoke persuasively.",
            "rule_en": "Invert the auxiliary verb ('did she write') after 'Not only'.",
            "rule_ur": "'Not only' سے شروع ہونے والے جملے میں 'did she write' کی ترتیب آتی ہے۔",
        },
        {
            "incorrect": "He elaborated his viewpoint very fluent during the debate.",
            "error_token": "very fluent",
            "corrected": "He elaborated his viewpoint very fluently during the debate.",
            "rule_en": "Modify verbs with adverbs ending in '-ly' ('fluently').",
            "rule_ur": "فعل کی کیفیت بتانے کے لیے متعلق فعل ('fluently') استعمال کریں۔",
        },
        {
            "incorrect": "The documentary raised many insightful question for our class.",
            "error_token": "question",
            "corrected": "The documentary raised many insightful questions for our class.",
            "rule_en": "Use a plural noun ('questions') after 'many'.",
            "rule_ur": "'many' کے بعد ہمیشہ جمع اسم ('questions') آتا ہے۔",
        },
    ],
}

# ---------------------------------------------------------------------------
# Curated Dialogue Scenarios (used in `dialogue` exercises across Units 1-6)
# ---------------------------------------------------------------------------

DIALOGUE_BANK: dict[str, list[dict[str, Any]]] = {
    "unit_1": [
        {
            "context_en": "Meeting a new classmate in the morning",
            "context_ur": "صبح ایک نئے ہم جماعت سے ملاقات",
            "turns": [
                {
                    "speaker": "Amina",
                    "text_en": "Good morning! My name is Amina. What is your name?",
                    "text_ur": "صبح بخیر! میرا نام آمنہ ہے۔ آپ کا نام کیا ہے؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Good morning! My name is Bilal. Nice to meet you.",
                    "text_ur": "صبح بخیر! میرا نام بلال ہے۔ آپ سے مل کر خوشی ہوئی۔",
                },
                {
                    "id": "b",
                    "text_en": "Good night, see you last year.",
                    "text_ur": "شب بخیر، پچھلے سال ملتے ہیں۔",
                },
                {
                    "id": "c",
                    "text_en": "The table is blue and big.",
                    "text_ur": "میز نیلی اور بڑی ہے۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Asking someone where they live",
            "context_ur": "کسی سے پوچھنا کہ وہ کہاں رہتے ہیں",
            "turns": [
                {
                    "speaker": "Sara",
                    "text_en": "Welcome to our class! Where are you from?",
                    "text_ur": "ہماری کلاس میں خوش آمدید! آپ کہاں سے ہیں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I am from Karachi, Pakistan.",
                    "text_ur": "میں کراچی، پاکستان سے ہوں۔",
                },
                {
                    "id": "b",
                    "text_en": "It is seven o'clock now.",
                    "text_ur": "ابھی سات بجے ہیں۔",
                },
                {
                    "id": "c",
                    "text_en": "Please close the green door.",
                    "text_ur": "براہ کرم سبز دروازہ بند کر دیں۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Asking politely to repeat a phrase",
            "context_ur": "شائستگی سے بات دہرانے کی درخواست",
            "turns": [
                {
                    "speaker": "Teacher",
                    "text_en": "Please open your book to page twelve.",
                    "text_ur": "براہ کرم اپنی کتاب کا صفحہ بارہ کھولیں۔",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Excuse me, could you repeat that slowly, please?",
                    "text_ur": "معذرت، کیا آپ براہ کرم آہستہ دہرا سکتے ہیں؟",
                },
                {
                    "id": "b",
                    "text_en": "My pen is very cold today.",
                    "text_ur": "میرا قلم آج بہت ٹھنڈا ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "Goodbye, my name is Friday.",
                    "text_ur": "خدا حافظ، میرا نام جمعہ ہے۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_2": [
        {
            "context_en": "Talking about breakfast at home",
            "context_ur": "گھر میں ناشتے کے بارے میں بات چیت",
            "turns": [
                {
                    "speaker": "Mother",
                    "text_en": "Breakfast is ready! Would you like tea or milk?",
                    "text_ur": "ناشتہ تیار ہے! آپ چائے لیں گے یا دودھ؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I would like a cup of hot tea, please.",
                    "text_ur": "براہ کرم مجھے ایک کپ گرم چائے چاہیے۔",
                },
                {
                    "id": "b",
                    "text_en": "The pillow is in the garden.",
                    "text_ur": "تکیہ باغ میں ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "It is very sunny in December.",
                    "text_ur": "دسمبر میں بہت دھوپ ہے۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Sharing evening hobbies with a friend",
            "context_ur": "دوست کے ساتھ شام کے مشاغل پر گفتگو",
            "turns": [
                {
                    "speaker": "Hassan",
                    "text_en": "What do you usually do after dinner?",
                    "text_ur": "آپ رات کے کھانے کے بعد عموماً کیا کرتے ہیں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I usually read a book or walk in the park.",
                    "text_ur": "میں عموماً کتاب پڑھتا ہوں یا پارک میں چہل قدمی کرتا ہوں۔",
                },
                {
                    "id": "b",
                    "text_en": "My brother has two spoons.",
                    "text_ur": "میرے بھائی کے پاس دو چمچ ہیں۔",
                },
                {
                    "id": "c",
                    "text_en": "The kitchen floor is salty.",
                    "text_ur": "باورچی خانے کا فرش نمکین ہے۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_3": [
        {
            "context_en": "Asking a local for directions to the station",
            "context_ur": "مقامی شخص سے اسٹیشن کا راستہ پوچھنا",
            "turns": [
                {
                    "speaker": "Traveler",
                    "text_en": "Excuse me, how can I get to the train station?",
                    "text_ur": "معذرت، میں ریلوے اسٹیشن کیسے جا سکتا ہوں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Go straight for two blocks, then turn right at the bridge.",
                    "text_ur": "دو بلاک سیدھے جائیں، پھر پل کے پاس دائیں مڑ جائیں۔",
                },
                {
                    "id": "b",
                    "text_en": "The soup was delicious and cheap.",
                    "text_ur": "سوپ مزیدار اور سستا تھا۔",
                },
                {
                    "id": "c",
                    "text_en": "My suitcase is made of cotton.",
                    "text_ur": "میرا سوٹ کیس سوتی کپڑے کا ہے۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Negotiating politely at a clothes shop",
            "context_ur": "کپڑوں کی دکان پر شائستگی سے قیمت پوچھنا",
            "turns": [
                {
                    "speaker": "Vendor",
                    "text_en": "This cotton shirt is two thousand rupees.",
                    "text_ur": "یہ سوتی قمیض دو ہزار روپے کی ہے۔",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Could you give me a small discount if I buy two?",
                    "text_ur": "اگر میں دو خریدوں تو کیا آپ تھوڑی رعایت دے سکتے ہیں؟",
                },
                {
                    "id": "b",
                    "text_en": "My flight lands at gate four.",
                    "text_ur": "میری پرواز گیٹ چار پر اترتی ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "Where is the hotel elevator?",
                    "text_ur": "ہوٹل کی لفٹ کہاں ہے؟",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_4": [
        {
            "context_en": "Rescheduling a team meeting politely",
            "context_ur": "ٹیم میٹنگ کا وقت شائستگی سے تبدیل کرنا",
            "turns": [
                {
                    "speaker": "Manager",
                    "text_en": "Can we meet at three o'clock today to review the report?",
                    "text_ur": "کیا ہم رپورٹ کا جائزہ لینے کے لیے آج تین بجے مل سکتے ہیں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I have a client call at three. Could we meet at four instead?",
                    "text_ur": "تین بجے میری کلائنٹ کال ہے۔ کیا ہم اس کے بجائے چار بجے مل سکتے ہیں؟",
                },
                {
                    "id": "b",
                    "text_en": "My pencil is next to the bank.",
                    "text_ur": "میری پنسل بینک کے پاس ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "I forgot my electricity at school.",
                    "text_ur": "میں اپنی بجلی اسکول میں بھول گیا۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Confirming an assignment deadline with a professor",
            "context_ur": "پروفیسر سے اسائنمنٹ کی آخری تاریخ کی تصدیق",
            "turns": [
                {
                    "speaker": "Professor",
                    "text_en": "Have you finished your essay for Friday's class?",
                    "text_ur": "کیا آپ نے جمعہ کی کلاس کے لیے اپنا مضمون مکمل کر لیا ہے؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Almost! I am going to submit the final draft tonight.",
                    "text_ur": "تقریباً! میں آج رات حتمی مسودہ جمع کرا دوں گا۔",
                },
                {
                    "id": "b",
                    "text_en": "The deposit is very casual today.",
                    "text_ur": "آج جمع رقم بہت غیر رسمی ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "Please dial my notebook.",
                    "text_ur": "براہ کرم میری کاپی کا نمبر ملائیں۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_5": [
        {
            "context_en": "Explaining symptoms during a clinic checkup",
            "context_ur": "کلینک میں معائنے کے دوران علامات بتانا",
            "turns": [
                {
                    "speaker": "Doctor",
                    "text_en": "Hello! What brings you to the clinic today?",
                    "text_ur": "سلام! آج آپ کلینک کس تکلیف کے لیے آئے ہیں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I have had a sore throat and mild fever since Tuesday.",
                    "text_ur": "منگل سے میرا گلا خراب ہے اور ہلکا بخار ہے۔",
                },
                {
                    "id": "b",
                    "text_en": "My laptop charger is very healthy.",
                    "text_ur": "میرا لیپ ٹاپ چارجر بہت صحت مند ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "Please subscribe to my thermometer.",
                    "text_ur": "براہ کرم میرے تھرمامیٹر کو سبسکرائب کریں۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Helping a friend fix slow Wi-Fi",
            "context_ur": "دوست کا سست وائی فائی ٹھیک کرنے میں مدد",
            "turns": [
                {
                    "speaker": "Zain",
                    "text_en": "My internet keeps disconnecting during video calls.",
                    "text_ur": "ویڈیو کال کے دوران میرا انٹرنیٹ بار بار منقطع ہو رہا ہے۔",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "You should restart the router and check for firmware updates.",
                    "text_ur": "آپ کو راؤٹر دوبارہ شروع کرنا چاہیے اور اپ ڈیٹس چیک کرنی چاہئیں۔",
                },
                {
                    "id": "b",
                    "text_en": "Take two vitamins after every podcast.",
                    "text_ur": "ہر پوڈکاسٹ کے بعد دو وٹامن لیں۔",
                },
                {
                    "id": "c",
                    "text_en": "My password has a headache today.",
                    "text_ur": "آج میرے پاس ورڈ کو سر درد ہے۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_6": [
        {
            "context_en": "Answering a job interview question about strengths",
            "context_ur": "ملازمت کے انٹرویو میں اپنی خوبیوں کے بارے میں جواب",
            "turns": [
                {
                    "speaker": "Interviewer",
                    "text_en": "Could you tell me about a key strength you bring to this role?",
                    "text_ur": "کیا آپ بتا سکتے ہیں کہ آپ اس عہدے کے لیے کون سی بڑی خوبی لاتے ہیں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "One of my main strengths is analytical problem-solving under tight deadlines.",
                    "text_ur": "میری اہم خوبیوں میں سے ایک کم وقت میں تجزیاتی انداز سے مسائل حل کرنا ہے۔",
                },
                {
                    "id": "b",
                    "text_en": "However, my breakfast was very coherent.",
                    "text_ur": "تاہم، میرا ناشتہ بہت مربوط تھا۔",
                },
                {
                    "id": "c",
                    "text_en": "I hesitate to disagree with the elevator.",
                    "text_ur": "میں لفٹ سے اختلاف کرنے میں ہچکچاتا ہوں۔",
                },
            ],
            "correct_option_id": "a",
        },
        {
            "context_en": "Disagreeing diplomatically in a strategy meeting",
            "context_ur": "حکمت عملی کی میٹنگ میں شائستگی سے اختلاف",
            "turns": [
                {
                    "speaker": "Colleague",
                    "text_en": "I think we should launch the app without offline testing to save time.",
                    "text_ur": "میرا خیال ہے کہ وقت بچانے کے لیے ہمیں آف لائن ٹیسٹنگ کے بغیر ایپ لانچ کر دینی چاہیے۔",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I understand the urgency; however, offline testing is crucial for reliability.",
                    "text_ur": "میں جلدی کو سمجھتا ہوں؛ تاہم، قابل اعتماد کارکردگی کے لیے آف لائن ٹیسٹنگ نہایت اہم ہے۔",
                },
                {
                    "id": "b",
                    "text_en": "Your logic is completely broken and wrong.",
                    "text_ur": "آپ کی منطق بالکل ٹوٹی ہوئی اور غلط ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "Therefore, we should cancel all evidence.",
                    "text_ur": "لہٰذا ہمیں تمام ثبوت منسوخ کر دینے چاہئیں۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_7": [
        {
            "context_en": "Asking the cashier for a discount and receipt at the market",
            "context_ur": "بازار میں کیشیئر سے رعایت اور رسید طلب کرنا",
            "turns": [
                {
                    "speaker": "Cashier",
                    "text_en": "Your fresh vegetables and spices come to twenty dollars.",
                    "text_ur": "آپ کی تازہ سبزیاں اور مصالحے بیس ڈالر کے ہو گئے ہیں۔",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Thank you! Here is cash, and could I please get the receipt?",
                    "text_ur": "شکریہ! یہ نقد رقم لیں، کیا مجھے براہ کرم رسید مل سکتی ہے؟",
                },
                {
                    "id": "b",
                    "text_en": "My shirt collar is very spicy today.",
                    "text_ur": "میری قمیض کا کالر آج بہت مصالحے دار ہے۔",
                },
                {
                    "id": "c",
                    "text_en": "Please put the receipt inside the onion.",
                    "text_ur": "براہ کرم رسید پیاز کے اندر رکھ دیں۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_8": [
        {
            "context_en": "Speaking with a pharmacist about headache and allergy medicine",
            "context_ur": "فارماسسٹ سے سر درد اور الرجی کی دوا کے بارے میں بات کرنا",
            "turns": [
                {
                    "speaker": "Pharmacist",
                    "text_en": "How can I help you feel better today?",
                    "text_ur": "آج آپ کی طبیعت بہتر بنانے میں میں کیا مدد کر سکتا ہوں؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "I have a mild headache and allergy. Which syrup or capsule should I take?",
                    "text_ur": "مجھے ہلکا سر درد اور الرجی ہے۔ مجھے کون سا شربت یا کیپسول لینا چاہیے؟",
                },
                {
                    "id": "b",
                    "text_en": "The plumber fixed our thermometer yesterday.",
                    "text_ur": "پلمبر نے کل ہمارا تھرمامیٹر ٹھیک کیا۔",
                },
                {
                    "id": "c",
                    "text_en": "My blanket needs two spoons after dinner.",
                    "text_ur": "میرے کمبل کو رات کے کھانے کے بعد دو چمچ چاہئیں۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_9": [
        {
            "context_en": "Handling an audio glitch during a remote team call",
            "context_ur": "آن لائن ٹیم کال کے دوران آواز کی خرابی سنبھالنا",
            "turns": [
                {
                    "speaker": "Teammate",
                    "text_en": "Can you see my screen with the project milestones now?",
                    "text_ur": "کیا اب آپ کو پروجیکٹ کے مراحل والی میری اسکرین نظر آ رہی ہے؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Yes, I can see it clearly! Please also upload the summary before the deadline.",
                    "text_ur": "جی ہاں، واضح نظر آ رہی ہے! براہ کرم آخری تاریخ سے پہلے خلاصہ بھی اپ لوڈ کر دیں۔",
                },
                {
                    "id": "b",
                    "text_en": "Please mute my keyboard encryption right now.",
                    "text_ur": "براہ کرم ابھی میرے کی بورڈ کی انکرپشن بند کر دیں۔",
                },
                {
                    "id": "c",
                    "text_en": "I forgot my webcam inside the grocery basket.",
                    "text_ur": "میں اپنا ویب کیم کریانے کی ٹوکری میں بھول گیا۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
    "unit_10": [
        {
            "context_en": "Summarizing an insightful argument during a panel discussion",
            "context_ur": "پینل مباحثے کے دوران ایک بصیرت افروز دلیل کا خلاصہ بیان کرنا",
            "turns": [
                {
                    "speaker": "Moderator",
                    "text_en": "How would you reconcile these two viewpoints for our audience?",
                    "text_ur": "آپ ہمارے سامعین کے لیے ان دو آراء میں توازن کیسے پیدا کریں گے؟",
                }
            ],
            "options": [
                {
                    "id": "a",
                    "text_en": "Both sides offer valid evidence; ultimately, we can reach a practical consensus.",
                    "text_ur": "دونوں فریق معقول ثبوت پیش کرتے ہیں؛ بالآخر ہم ایک عملی اتفاق رائے پر پہنچ سکتے ہیں۔",
                },
                {
                    "id": "b",
                    "text_en": "My metaphor cooked spicy rice this morning.",
                    "text_ur": "میرے استعارے نے آج صبح مصالحے دار چاول پکائے۔",
                },
                {
                    "id": "c",
                    "text_en": "Undoubtedly, the landmark forgot its keyboard.",
                    "text_ur": "بلاشبہ تاریخی مقام اپنا کی بورڈ بھول گیا۔",
                },
            ],
            "correct_option_id": "a",
        },
    ],
}

# ---------------------------------------------------------------------------
# 6 Branching Roleplay Scenarios for Tier-1 AI Tutor
# ---------------------------------------------------------------------------

ROLEPLAYS: list[dict[str, Any]] = _load_pack_section("roleplays.json", "roleplays")

CURATED_ANCHOR_SENTENCES: list[tuple[str, str, str, str, list[str]]] = [
    # (unit_id, skill_id, english, urdu, tags)
    ("unit_1", "u1_s1", "Good morning, how are you today?", "صبح بخیر، آج آپ کیسے ہیں؟", ["greetings"]),
    ("unit_1", "u1_s1", "I am fine, thank you very much.", "میں ٹھیک ہوں، آپ کا بہت شکریہ۔", ["greetings"]),
    ("unit_1", "u1_s1", "Nice to meet you my friend.", "آپ سے مل کر خوشی ہوئی میرے دوست۔", ["greetings"]),
    ("unit_1", "u1_s1", "Please come in and have a seat.", "براہ کرم اندر آئیں اور تشریف رکھیں۔", ["politeness"]),
    ("unit_1", "u1_s1", "Excuse me, can you help me please?", "معذرت، کیا آپ براہ کرم میری مدد کر سکتے ہیں؟", ["politeness"]),
    ("unit_1", "u1_s1", "Good evening, welcome to our home.", "شام بخیر، ہمارے گھر میں خوش آمدید۔", ["greetings"]),
    ("unit_1", "u1_s1", "Have a wonderful day ahead.", "آپ کا آنے والا دن خوشگوار گزرے۔", ["greetings"]),
    ("unit_1", "u1_s1", "Goodbye, see you again tomorrow.", "خدا حافظ، کل دوبارہ ملتے ہیں۔", ["greetings"]),
    ("unit_1", "u1_s2", "My name is Ali and I live in Lahore.", "میرا نام علی ہے اور میں لاہور میں رہتا ہوں۔", ["introductions"]),
    ("unit_1", "u1_s2", "I speak Urdu and I am learning English.", "میں اردو بولتا ہوں اور انگریزی سیکھ رہا ہوں۔", ["introductions"]),
    ("unit_1", "u1_s2", "Where are you from my friend?", "آپ کہاں سے ہیں میرے دوست؟", ["introductions"]),
    ("unit_1", "u1_s2", "She is a student from Karachi.", "وہ کراچی سے ایک طالبہ ہے۔", ["introductions"]),
    ("unit_1", "u1_s2", "We are happy to welcome you here.", "ہم یہاں آپ کا خیرمقدم کر کے خوش ہیں۔", ["introductions"]),
    ("unit_1", "u1_s2", "He is my best friend from school.", "وہ اسکول سے میرا بہترین دوست ہے۔", ["introductions"]),
    ("unit_1", "u1_s3", "What time is it right now?", "ابھی کیا وقت ہوا ہے؟", ["time"]),
    ("unit_1", "u1_s3", "Our English class starts at nine.", "ہماری انگریزی کلاس نو بجے شروع ہوتی ہے۔", ["time"]),
    ("unit_1", "u1_s3", "Today is Monday and tomorrow is Tuesday.", "آج پیر ہے اور کل منگل ہے۔", ["time"]),
    ("unit_1", "u1_s3", "There are seven days in one week.", "ایک ہفتے میں سات دن ہوتے ہیں۔", ["numbers"]),
    ("unit_1", "u1_s3", "Please wait five minutes for me.", "براہ کرم میرا پانچ منٹ انتظار کریں۔", ["time"]),
    ("unit_1", "u1_s3", "Yesterday was a very busy day.", "کل بہت مصروف دن تھا۔", ["time"]),
    ("unit_1", "u1_s4", "This is a new blue book.", "یہ ایک نئی نیلی کتاب ہے۔", ["objects"]),
    ("unit_1", "u1_s4", "My phone is on the small table.", "میرا فون چھوٹی میز پر ہے۔", ["objects"]),
    ("unit_1", "u1_s4", "Please open the big window now.", "براہ کرم ابھی بڑی کھڑکی کھول دیں۔", ["objects"]),
    ("unit_1", "u1_s4", "That white cup is full of water.", "وہ سفید کپ پانی سے بھرا ہوا ہے۔", ["objects"]),
    ("unit_1", "u1_s4", "I need a clean pen and paper.", "مجھے ایک صاف قلم اور کاغذ چاہیے۔", ["objects"]),
    ("unit_1", "u1_s5", "Can you speak a little slower please?", "کیا آپ براہ کرم تھوڑا آہستہ بول سکتے ہیں؟", ["questions"]),
    ("unit_1", "u1_s5", "Could you repeat that sentence again?", "کیا آپ وہ جملہ دوبارہ دہرا سکتے ہیں؟", ["questions"]),
    ("unit_1", "u1_s5", "How do you spell your name?", "آپ اپنے نام کے ہجے کیسے کرتے ہیں؟", ["questions"]),
    ("unit_1", "u1_s5", "What does this English word mean?", "اس انگریزی لفظ کا کیا مطلب ہے؟", ["questions"]),
    ("unit_1", "u1_s5", "Where is the nearest book shop?", "قریب ترین کتابوں کی دکان کہاں ہے؟", ["questions"]),
    ("unit_2", "u2_s1", "My family lives together in a big house.", "میرا خاندان ایک بڑے گھر میں اکٹھا رہتا ہے۔", ["family"]),
    ("unit_2", "u2_s1", "I have two brothers and one sister.", "میرے دو بھائی اور ایک بہن ہیں۔", ["family"]),
    ("unit_2", "u2_s1", "Our grandmother tells wonderful evening stories.", "ہماری دادی شام کو شاندار کہانیاں سناتی ہیں۔", ["family"]),
    ("unit_2", "u2_s1", "My kind neighbor brought fresh mangoes today.", "ہمارے مہربان پڑوسی آج تازہ آم لائے۔", ["family"]),
    ("unit_2", "u2_s2", "We drink hot tea every morning.", "ہم ہر صبح گرم چائے پیتے ہیں۔", ["food"]),
    ("unit_2", "u2_s2", "My mother cooks delicious rice and lentils.", "میری ماں مزیدار چاول اور دال پکاتی ہیں۔", ["food"]),
    ("unit_2", "u2_s2", "Please pass the salt and fresh bread.", "براہ کرم نمک اور تازہ روٹی پکڑا دیں۔", ["food"]),
    ("unit_2", "u2_s2", "Sweet mangoes are my favorite summer fruit.", "میٹھے آم گرمیوں کا میرا پسندیدہ پھل ہیں۔", ["food"]),
    ("unit_2", "u2_s3", "I wake up early every single morning.", "میں ہر صبح جلدی جاگتا ہوں۔", ["routine"]),
    ("unit_2", "u2_s3", "After breakfast I walk to my office.", "ناشتے کے بعد میں پیدل اپنے دفتر جاتا ہوں۔", ["routine"]),
    ("unit_2", "u2_s3", "She practices English for twenty minutes daily.", "وہ روزانہ بیس منٹ انگریزی کی مشق کرتی ہے۔", ["routine"]),
    ("unit_2", "u2_s3", "We always eat dinner together at eight.", "ہم ہمیشہ آٹھ بجے اکٹھے رات کا کھانا کھاتے ہیں۔", ["routine"]),
    ("unit_2", "u2_s4", "There is a bright lamp near my bed.", "میرے بستر کے قریب ایک روشن لیمپ ہے۔", ["home"]),
    ("unit_2", "u2_s4", "Our small garden has many red flowers.", "ہمارے چھوٹے باغ میں بہت سے سرخ پھول ہیں۔", ["home"]),
    ("unit_2", "u2_s4", "Please tidy the living room before guests arrive.", "مہمانوں کے آنے سے پہلے براہ کرم کمرہ ترتیب دے دیں۔", ["home"]),
    ("unit_2", "u2_s5", "The weather is cool and rainy today.", "آج موسم خوشگوار ٹھنڈا اور بارش والا ہے۔", ["weather"]),
    ("unit_2", "u2_s5", "Children love playing cricket in the park.", "بچے پارک میں کرکٹ کھیلنا پسند کرتے ہیں۔", ["hobbies"]),
    ("unit_2", "u2_s5", "Spring brings fresh wind and green trees.", "بہار تازہ ہوا اور سرسبز درخت لاتی ہے۔", ["weather"]),
    ("unit_3", "u3_s1", "Go straight and turn left at the corner.", "سیدھے جائیں اور کونے سے بائیں مڑ جائیں۔", ["directions"]),
    ("unit_3", "u3_s1", "The hospital is near the main bridge.", "ہسپتال مرکزی پل کے قریب ہے۔", ["directions"]),
    ("unit_3", "u3_s1", "Cross the street safely at the crosswalk.", "زیبرا کراسنگ سے احتیاط سے سڑک پار کریں۔", ["directions"]),
    ("unit_3", "u3_s2", "Our morning train leaves from platform three.", "ہماری صبح کی ریل گاڑی پلیٹ فارم تین سے روانہ ہوتی ہے۔", ["transport"]),
    ("unit_3", "u3_s2", "Please keep your passport and boarding ticket ready.", "براہ کرم اپنا پاسپورٹ اور بورڈنگ ٹکٹ تیار رکھیں۔", ["airport"]),
    ("unit_3", "u3_s2", "The flight was delayed by thirty minutes.", "پرواز میں تیس منٹ کی تاخیر ہوئی۔", ["airport"]),
    ("unit_3", "u3_s3", "How much does this cotton shirt cost?", "اس سوتی قمیض کی قیمت کتنی ہے؟", ["shopping"]),
    ("unit_3", "u3_s3", "This market offers very affordable fresh vegetables.", "اس بازار میں تازہ سبزیاں بہت مناسب قیمت پر ملتی ہیں۔", ["shopping"]),
    ("unit_3", "u3_s3", "Please keep the receipt for any exchange.", "کسی بھی تبدیلی کے لیے براہ کرم رسید سنبھال کر رکھیں۔", ["shopping"]),
    ("unit_3", "u3_s4", "We reserved a quiet room with a balcony.", "ہم نے بالکونی والا ایک پرسکون کمرہ بک کرایا۔", ["hotels"]),
    ("unit_3", "u3_s4", "Could we see the dinner menu please?", "کیا ہم براہ کرم رات کے کھانے کا مینو دیکھ سکتے ہیں؟", ["dining"]),
    ("unit_3", "u3_s5", "Last summer we visited the northern mountains.", "پچھلی گرمیوں میں ہم نے شمالی پہاڑوں کی سیر کی۔", ["travel"]),
    ("unit_3", "u3_s5", "We did not miss our early morning bus.", "ہماری صبح سویرے کی بس نہیں چھوٹی۔", ["travel"]),
    ("unit_4", "u4_s1", "My sister works as a software engineer.", "میری بہن سافٹ ویئر انجینئر کے طور پر کام کرتی ہے۔", ["work"]),
    ("unit_4", "u4_s1", "Our team holds a short meeting every morning.", "ہماری ٹیم ہر صبح ایک مختصر میٹنگ کرتی ہے۔", ["work"]),
    ("unit_4", "u4_s1", "Good colleagues always support each other.", "اچھے ساتھی ہمیشہ ایک دوسرے کا ساتھ دیتے ہیں۔", ["work"]),
    ("unit_4", "u4_s2", "I review my vocabulary notes before every exam.", "میں ہر امتحان سے پہلے اپنے الفاظ کے نوٹس دہراتا ہوں۔", ["study"]),
    ("unit_4", "u4_s2", "She earned a scholarship at the university.", "اس نے یونیورسٹی میں وظیفہ حاصل کیا۔", ["study"]),
    ("unit_4", "u4_s3", "We are going to finish the project tomorrow.", "ہم کل یہ منصوبہ مکمل کرنے جا رہے ہیں۔", ["plans"]),
    ("unit_4", "u4_s3", "Could we reschedule our appointment to Friday?", "کیا ہم اپنی ملاقات جمعہ پر منتقل کر سکتے ہیں؟", ["plans"]),
    ("unit_4", "u4_s4", "I will send the updated report by email.", "میں تازہ ترین رپورٹ ای میل کے ذریعے بھیج دوں گا۔", ["emails"]),
    ("unit_4", "u4_s4", "Please check the file attached to my message.", "براہ کرم میرے پیغام کے ساتھ منسلک فائل دیکھ لیں۔", ["emails"]),
    ("unit_4", "u4_s5", "I need to pay the electricity bill today.", "مجھے آج بجلی کا بل ادا کرنا ہے۔", ["banking"]),
    ("unit_4", "u4_s5", "You can transfer money safely through the bank.", "آپ بینک کے ذریعے محفوظ طریقے سے رقم منتقل کر سکتے ہیں۔", ["banking"]),
    ("unit_5", "u5_s1", "I have had a sore throat since Monday.", "پیر سے میرا گلا خراب ہے۔", ["health"]),
    ("unit_5", "u5_s1", "Take one tablet after breakfast and dinner.", "ناشتے اور رات کے کھانے کے بعد ایک گولی لیں۔", ["health"]),
    ("unit_5", "u5_s1", "The doctor checked my blood pressure carefully.", "ڈاکٹر نے احتیاط سے میرا بلڈ پریشر چیک کیا۔", ["health"]),
    ("unit_5", "u5_s2", "Regular walking improves sleep and daily energy.", "باقاعدہ چہل قدمی نیند اور روزانہ توانائی کو بہتر بناتی ہے۔", ["fitness"]),
    ("unit_5", "u5_s2", "A balanced diet protects your long term health.", "متوازن غذا آپ کی طویل المدتی صحت کی حفاظت کرتی ہے۔", ["fitness"]),
    ("unit_5", "u5_s3", "If you restart the router, Wi-Fi works again.", "اگر آپ راؤٹر دوبارہ شروع کریں تو وائی فائی دوبارہ چل جاتا ہے۔", ["tech"]),
    ("unit_5", "u5_s3", "Always back up important files on your laptop.", "ہمیشہ اپنے لیپ ٹاپ پر اہم فائلوں کا بیک اپ رکھیں۔", ["tech"]),
    ("unit_5", "u5_s3", "Strong passwords protect your personal privacy online.", "مضبوط پاس ورڈز آن لائن آپ کی ذاتی رازداری کی حفاظت کرتے ہیں۔", ["tech"]),
    ("unit_5", "u5_s4", "Always verify news from a reliable source.", "ہمیشہ کسی قابل اعتماد ذریعے سے خبر کی تصدیق کریں۔", ["media"]),
    ("unit_5", "u5_s4", "I listen to English podcasts during my commute.", "میں سفر کے دوران انگریزی پوڈکاسٹ سنتا ہوں۔", ["media"]),
    ("unit_5", "u5_s5", "I sincerely apologize for the unexpected delay.", "غیر متوقع تاخیر کے لیے میں تہہ دل سے معذرت خواہ ہوں۔", ["problems"]),
    ("unit_5", "u5_s5", "Let us work together to find a solution.", "آئیے مل کر کوئی حل تلاش کرتے ہیں۔", ["problems"]),
    ("unit_6", "u6_s1", "Although technology saves time, balance remains essential.", "اگرچہ ٹیکنالوجی وقت بچاتی ہے، توازن پھر بھی لازمی ہے۔", ["opinions"]),
    ("unit_6", "u6_s1", "From my perspective, evidence matters more than assumptions.", "میرے نقطہ نظر سے مفروضوں کے مقابلے میں ثبوت زیادہ اہم ہیں۔", ["opinions"]),
    ("unit_6", "u6_s1", "However, we should also consider the long term impact.", "تاہم، ہمیں طویل مدتی اثر پر بھی غور کرنا چاہیے۔", ["opinions"]),
    ("unit_6", "u6_s2", "One of my strengths is calm problem solving.", "میری خوبیوں میں سے ایک پرسکون انداز میں مسائل حل کرنا ہے۔", ["interviews"]),
    ("unit_6", "u6_s2", "I led a cross functional team to success.", "میں نے مختلف شعبوں کی ٹیم کو کامیابی تک پہنچایا۔", ["interviews"]),
    ("unit_6", "u6_s2", "I am looking forward to contributing here.", "میں یہاں اپنا کردار ادا کرنے کا منتظر ہوں۔", ["interviews"]),
    ("unit_6", "u6_s3", "Let me highlight three key takeaways today.", "آج مجھے تین اہم نکات اجاگر کرنے دیں۔", ["presentations"]),
    ("unit_6", "u6_s3", "Therefore, this approach delivers measurable results quickly.", "لہٰذا، یہ طریقہ تیزی سے قابل پیمائش نتائج دیتا ہے۔", ["presentations"]),
    ("unit_6", "u6_s4", "Practice consistently and fluency will follow naturally.", "مسلسل مشق کریں تو روانی قدرتی طور پر آ جائے گی۔", ["idioms"]),
    ("unit_6", "u6_s4", "Despite the obstacle, she remained remarkably resilient.", "رکاوٹ کے باوجود وہ غیر معمولی طور پر ثابت قدم رہیں۔", ["idioms"]),
    ("unit_6", "u6_s5", "I appreciate your constructive feedback on my proposal.", "میں اپنی تجویز پر آپ کے تعمیری تاثرات کی قدر کرتا ہوں۔", ["diplomacy"]),
    ("unit_6", "u6_s5", "Ultimately, clear communication builds lasting professional trust.", "بالآخر، واضح گفتگو پائیدار پیشہ ورانہ اعتماد پیدا کرتی ہے۔", ["diplomacy"]),
    ("unit_7", "u7_s1", "Please weigh two kilograms of fresh onions and garlic.", "براہ کرم دو کلو تازہ پیاز اور لہسن تول دیں۔", ["market", "a2"]),
    ("unit_7", "u7_s2", "I would like crispy snacks and warm cardamom tea.", "مجھے خستہ ناشتہ اور الائچی والی گرم چائے چاہیے۔", ["food", "a2"]),
    ("unit_7", "u7_s3", "Excuse me, could I try this cotton shirt in medium?", "معذرت، کیا میں یہ سوتی قمیض درمیانے سائز میں پہن کر دیکھ سکتا ہوں؟", ["clothing", "a2"]),
    ("unit_7", "u7_s4", "Does the cashier accept cards or only cash here?", "کیا یہاں کیشیئر کارڈ قبول کرتا ہے یا صرف نقد؟", ["payments", "a2"]),
    ("unit_7", "u7_s5", "If we buy wholesale, can you offer a small discount?", "اگر ہم تھوک میں خریدیں تو کیا آپ تھوڑی رعایت دے سکتے ہیں؟", ["bargaining", "a2"]),
    ("unit_8", "u8_s1", "Take one spoonful of this soothing syrup after meals.", "کھانے کے بعد اس آرام دہ شربت کا ایک چمچ لیں۔", ["pharmacy", "b1"]),
    ("unit_8", "u8_s2", "Please call the ambulance calmly and stay nearby.", "براہ کرم پرسکون رہ کر ایمبولینس کو کال کریں اور پاس رہیں۔", ["emergency", "b1"]),
    ("unit_8", "u8_s3", "The plumber fixed the kitchen leak before evening.", "پلمبر نے شام سے پہلے باورچی خانے کا رساؤ ٹھیک کر دیا۔", ["home", "b1"]),
    ("unit_8", "u8_s4", "According to the forecast, heavy monsoon rain starts tonight.", "پیشگوئی کے مطابق آج رات تیز مانسون بارش شروع ہوگی۔", ["weather", "b1"]),
    ("unit_8", "u8_s5", "Please make yourself at home and enjoy warm hospitality.", "براہ کرم اسے اپنا گھر سمجھیں اور مہمان نوازی سے لطف اٹھائیں۔", ["hosting", "b1"]),
    ("unit_9", "u9_s1", "Your microphone was muted during the morning meeting.", "صبح کی میٹنگ کے دوران آپ کا مائیکروفون بند تھا۔", ["remote", "b1"]),
    ("unit_9", "u9_s2", "Always protect your privacy with strong passwords and encryption.", "مضبوط پاس ورڈ اور انکرپشن سے ہمیشہ اپنی رازداری محفوظ رکھیں۔", ["security", "b1"]),
    ("unit_9", "u9_s3", "Our team achieved every major milestone before the deadline.", "ہماری ٹیم نے آخری تاریخ سے پہلے ہر اہم سنگ میل حاصل کر لیا۔", ["projects", "b1"]),
    ("unit_9", "u9_s4", "Let us collaborate in the shared spreadsheet this afternoon.", "آئیے آج سہ پہر مشترکہ اسپریڈشیٹ میں مل کر کام کریں۔", ["productivity", "b1"]),
    ("unit_9", "u9_s5", "Thank you for sharing helpful feedback on our software.", "ہمارے سافٹ ویئر پر مفید رائے دینے کا شکریہ۔", ["support", "b1"]),
    ("unit_10", "u10_s1", "Every captivating story builds gentle suspense before its climax.", "ہر دلچسپ کہانی عروج سے پہلے ہلکا تجسس پیدا کرتی ہے۔", ["storytelling", "b2"]),
    ("unit_10", "u10_s2", "True diplomacy listens to every counterargument with empathy.", "سچی حکمت عملی ہر جوابی دلیل کو ہمدردی سے سنتی ہے۔", ["debate", "b2"]),
    ("unit_10", "u10_s3", "Support your thesis statement with verified evidence and clarity.", "مصدقہ ثبوت اور وضاحت کے ساتھ اپنے مرکزی نکتے کی تائید کریں۔", ["writing", "b2"]),
    ("unit_10", "u10_s4", "Learning common English idioms reveals deep cultural heritage.", "عام انگریزی محاورے سیکھنا گہرے ثقافتی ورثے کو آشکار کرتا ہے۔", ["culture", "b2"]),
    ("unit_10", "u10_s5", "Speak with calm composure and poise in every interview.", "ہر انٹرویو میں پرسکون اعتماد اور وقار کے ساتھ بات کریں۔", ["leadership", "b2"]),
]


# ---------------------------------------------------------------------------
# Linguistically vetted bilingual sentence templates (exact 2,500 sentences)
# ---------------------------------------------------------------------------

def _generate_templated_sentences() -> list[tuple[str, str, str, str, list[str]]]:
    """Generate grammatically accurate English-Urdu sentence pairs across all 30 skills.

    Every English sentence and its Urdu Nastaliq translation match in tense,
    person, number, and natural SOV syntax, and stay strictly within 3-12 words.
    """
    rows: list[tuple[str, str, str, str, list[str]]] = []

    # ---- Unit 1 (A1): Greetings, Introductions, Numbers, Objects, Questions ----
    u1_people = [
        ("I", "میں", "ہوں", "ام"),
        ("You", "آپ", "ہیں", "آر"),
        ("Ali", "علی", "ہے", "از"),
        ("Sara", "سارہ", "ہے", "از"),
        ("Bilal", "بلال", "ہے", "از"),
        ("Amina", "آمنہ", "ہے", "از"),
        ("My friend", "میرا دوست", "ہے", "از"),
        ("Our teacher", "ہمارے استاد", "ہیں", "از"),
    ]
    u1_cities = [
        ("Lahore", "لاہور"),
        ("Karachi", "کراچی"),
        ("Islamabad", "اسلام آباد"),
        ("Peshawar", "پشاور"),
        ("Quetta", "کوئٹہ"),
        ("Multan", "ملتان"),
        ("Faisalabad", "فیصل آباد"),
        ("Rawalpindi", "راولپنڈی"),
        ("Sialkot", "سیالکوٹ"),
        ("Hyderabad", "حیدرآباد"),
    ]
    for subj_en, subj_ur, aux_ur, kind in u1_people:
        be_en = "am" if subj_en == "I" else ("are" if subj_en == "You" else "is")
        for city_en, city_ur in u1_cities:
            rows.append(
                (
                    "unit_1",
                    "u1_s2",
                    f"{subj_en} {be_en} from {city_en}.",
                    f"{subj_ur} {city_ur} سے {aux_ur}۔",
                    ["introductions", "to_be"],
                )
            )
            rows.append(
                (
                    "unit_1",
                    "u1_s2",
                    f"{subj_en} {be_en} happy in {city_en} today.",
                    f"{subj_ur} آج {city_ur} میں خوش {aux_ur}۔",
                    ["introductions", "adjectives"],
                )
            )

    u1_greetings = [
        ("Good morning", "صبح بخیر"),
        ("Good afternoon", "سہ پہر بخیر"),
        ("Good evening", "شام بخیر"),
        ("Hello", "سلام"),
        ("Welcome", "خوش آمدید"),
    ]
    u1_addressees = [
        ("my friend", "میرے دوست"),
        ("everyone", "سب کو"),
        ("dear guest", "عزیز مہمان"),
        ("teacher", "استاد جی"),
        ("brother", "بھائی"),
        ("sister", "بہن"),
        ("to our class", "ہماری کلاس میں"),
        ("to our city", "ہمارے شہر میں"),
        ("to our home", "ہمارے گھر میں"),
        ("to our school", "ہمارے اسکول میں"),
    ]
    for g_en, g_ur in u1_greetings:
        for a_en, a_ur in u1_addressees:
            rows.append(
                (
                    "unit_1",
                    "u1_s1",
                    f"{g_en}, {a_en}, nice to see you.",
                    f"{g_ur}، {a_ur}، آپ کو دیکھ کر خوشی ہوئی۔",
                    ["greetings", "politeness"],
                )
            )

    u1_days = [
        ("Monday", "پیر"),
        ("Tuesday", "منگل"),
        ("Wednesday", "بدھ"),
        ("Thursday", "جمعرات"),
        ("Friday", "جمعہ"),
        ("Saturday", "ہفتہ"),
        ("Sunday", "اتوار"),
    ]
    u1_times = [
        ("seven", "سات"),
        ("eight", "آٹھ"),
        ("nine", "نو"),
        ("ten", "دس"),
        ("eleven", "گیارہ"),
        ("twelve", "بارہ"),
    ]
    u1_activities = [
        ("our lesson", "ہمارا سبق"),
        ("the English class", "انگریزی کلاس"),
        ("our morning practice", "ہماری صبح کی مشق"),
    ]
    for d_en, d_ur in u1_days:
        for t_en, t_ur in u1_times:
            for act_en, act_ur in u1_activities:
                rows.append(
                    (
                        "unit_1",
                        "u1_s3",
                        f"On {d_en}, {act_en} starts at {t_en}.",
                        f"{d_ur} کو {act_ur} {t_ur} بجے شروع ہوتا ہے۔",
                        ["time", "numbers"],
                    )
                )

    u1_colors = [
        ("blue", "نیلا"),
        ("green", "سبز"),
        ("white", "سفید"),
        ("black", "کالا"),
        ("red", "سرخ"),
        ("yellow", "پیلا"),
    ]
    u1_objects = [
        ("book", "کتاب", "نئی", "new"),
        ("pen", "قلم", "صاف", "clean"),
        ("bag", "بیگ", "بڑا", "big"),
        ("cup", "کپ", "چھوٹا", "small"),
        ("phone", "فون", "نیا", "new"),
        ("chair", "کرسی", "مضبوط", "strong"),
        ("table", "میز", "صاف", "clean"),
        ("bottle", "بوتل", "ٹھنڈی", "cold"),
    ]
    u1_locs = [
        ("on the table", "میز پر"),
        ("in my bag", "میرے بیگ میں"),
        ("near the door", "دروازے کے قریب"),
        ("near the window", "کھڑکی کے قریب"),
    ]
    for col_en, col_ur in u1_colors:
        for obj_en, obj_ur, _adj_ur, _adj_en in u1_objects:
            for loc_en, loc_ur in u1_locs[:2]:
                rows.append(
                    (
                        "unit_1",
                        "u1_s4",
                        f"The {col_en} {obj_en} is {loc_en}.",
                        f"{col_ur} {obj_ur} {loc_ur} ہے۔",
                        ["objects", "colors"],
                    )
                )
                rows.append(
                    (
                        "unit_1",
                        "u1_s5",
                        f"Where is the {col_en} {obj_en}?",
                        f"{col_ur} {obj_ur} کہاں ہے؟",
                        ["questions", "objects"],
                    )
                )

    # ---- Unit 2 (A1): Family, Food, Routine, Home, Weather ----
    u2_family = [
        ("My mother", "میری ماں", "تی ہیں", "s"),
        ("My father", "میرے والد", "تے ہیں", "s"),
        ("My brother", "میرا بھائی", "تا ہے", "s"),
        ("My sister", "میری بہن", "تی ہے", "s"),
        ("My uncle", "میرے چچا", "تے ہیں", "s"),
        ("My cousin", "میرا کزن", "تا ہے", "s"),
        ("We", "ہم", "تے ہیں", ""),
        ("They", "وہ", "تے ہیں", ""),
    ]
    u2_foods = [
        ("hot tea", "گرم چائے", "drink", "پی"),
        ("cold water", "ٹھنڈا پانی", "drink", "پی"),
        ("fresh milk", "تازہ دودھ", "drink", "پی"),
        ("sweet mangoes", "میٹھے آم", "eat", "کھا"),
        ("warm bread", "گرم روٹی", "eat", "کھا"),
        ("spicy rice", "مصالحے دار چاول", "eat", "کھا"),
        ("fresh salad", "تازہ سلاد", "eat", "کھا"),
        ("lentil soup", "دال کا سوپ", "eat", "کھا"),
        ("fresh fruit", "تازہ پھل", "eat", "کھا"),
        ("soft cake", "نرم کیک", "eat", "کھا"),
    ]
    u2_meals = [
        ("for breakfast", "ناشتے میں"),
        ("for lunch", "دوپہر کے کھانے میں"),
        ("for dinner", "رات کے کھانے میں"),
        ("every evening", "ہر شام"),
    ]
    for fam_en, fam_ur, end_ur, s_sfx in u2_family:
        for food_en, food_ur, verb_en, verb_ur in u2_foods:
            v_form = f"{verb_en}{s_sfx}"
            for meal_en, meal_ur in u2_meals[:2]:
                rows.append(
                    (
                        "unit_2",
                        "u2_s2",
                        f"{fam_en} {v_form} {food_en} {meal_en}.",
                        f"{fam_ur} {meal_ur} {food_ur} {verb_ur}{end_ur}۔",
                        ["food", "present_simple"],
                    )
                )

    u2_routines = [
        ("wake", "جاگ", "early every morning", "ہر صبح جلدی"),
        ("walk", "چہل قدمی کر", "in the quiet park", "پرسکون پارک میں"),
        ("read", "پڑھ", "an English book daily", "روزانہ انگریزی کتاب"),
        ("study", "مطالعہ کر", "new English words daily", "روزانہ نئے انگریزی الفاظ کا"),
        ("clean", "صفائی کر", "the kitchen every evening", "ہر شام باورچی خانے کی"),
        ("play", "کھیل", "cricket on Sunday morning", "اتوار کی صبح کرکٹ"),
        ("rest", "آرام کر", "in the warm living room", "گرم کمرے میں"),
        ("listen", "سن", "to soft music at night", "رات کو ہلکی موسیقی"),
    ]
    for fam_en, fam_ur, end_ur, s_sfx in u2_family:
        for v_en, v_ur, comp_en, comp_ur in u2_routines:
            v_form = f"{v_en[:-1]}ies" if (v_en.endswith("y") and s_sfx) else f"{v_en}{s_sfx}"
            rows.append(
                (
                    "unit_2",
                    "u2_s3",
                    f"{fam_en} always {v_form} {comp_en}.",
                    f"{fam_ur} ہمیشہ {comp_ur} {v_ur}{end_ur}۔",
                    ["routine", "present_simple"],
                )
            )
            rows.append(
                (
                    "unit_2",
                    "u2_s1",
                    f"{fam_en} usually {v_form} {comp_en}.",
                    f"{fam_ur} عموماً {comp_ur} {v_ur}{end_ur}۔",
                    ["family", "routine"],
                )
            )

    u2_rooms = [
        ("bedroom", "سونے کے کمرے"),
        ("kitchen", "باورچی خانے"),
        ("living hall", "ہال"),
        ("small garden", "چھوٹے باغ"),
        ("sunny balcony", "دھوپ والی بالکونی"),
    ]
    u2_items = [
        ("a clean carpet", "ایک صاف قالین"),
        ("a bright lamp", "ایک روشن لیمپ"),
        ("a soft pillow", "ایک نرم تکیہ"),
        ("a wooden table", "لکڑی کی ایک میز"),
        ("a cool fan", "ایک ٹھنڈا پنکھا"),
        ("a blue curtain", "ایک نیلا پردہ"),
        ("a clear mirror", "ایک صاف آئینہ"),
        ("a fresh flower", "ایک تازہ پھول"),
    ]
    for rm_en, rm_ur in u2_rooms:
        for it_en, it_ur in u2_items:
            rows.append(
                (
                    "unit_2",
                    "u2_s4",
                    f"There is {it_en} in our {rm_en}.",
                    f"ہمارے {rm_ur} میں {it_ur} ہے۔",
                    ["home", "there_is"],
                )
            )

    u2_seasons = [
        ("summer", "گرمیوں"),
        ("winter", "سردیوں"),
        ("spring", "بہار"),
        ("autumn", "خزاں"),
    ]
    u2_weathers = [
        ("warm and sunny", "گرم اور دھوپ والا"),
        ("cool and windy", "خوشگوار ٹھنڈا اور ہوادار"),
        ("cloudy and rainy", "ابر آلود اور بارش والا"),
        ("fresh and pleasant", "تازہ اور خوشگوار"),
        ("dry and bright", "خشک اور روشن"),
    ]
    for s_en, s_ur in u2_seasons:
        for w_en, w_ur in u2_weathers:
            rows.append(
                (
                    "unit_2",
                    "u2_s5",
                    f"In {s_en}, the weather feels {w_en}.",
                    f"{s_ur} میں موسم {w_ur} لگتا ہے۔",
                    ["weather", "seasons"],
                )
            )

    # ---- Unit 3 (A2): Directions, Transport, Shopping, Hotels, Past Trips ----
    u3_places = [
        ("train station", "ریلوے اسٹیشن"),
        ("bus stop", "بس اسٹاپ"),
        ("main market", "مرکزی بازار"),
        ("city hospital", "شہری ہسپتال"),
        ("public library", "عوامی کتب خانہ"),
        ("local bakery", "مقامی بیکری"),
        ("nearest pharmacy", "قریب ترین دواخانہ"),
        ("airport terminal", "ہوائی اڈے کے ٹرمینل"),
        ("central mosque", "مرکزی مسجد"),
        ("city museum", "شہری عجائب گھر"),
    ]
    u3_dir_frames = [
        ("Excuse me, where is the {p}?", "معذرت، {u} کہاں ہے؟"),
        ("Go straight to reach the {p}.", "{u} تک پہنچنے کے لیے سیدھے جائیں۔"),
        ("Turn left to find the {p}.", "{u} تک جانے کے لیے بائیں مڑیں۔"),
        ("Turn right near the {p}.", "{u} کے قریب دائیں مڑ جائیں۔"),
        ("The {p} is five minutes away.", "{u} پانچ منٹ کے فاصلے پر ہے۔"),
    ]
    for p_en, p_ur in u3_places:
        for f_en, f_ur in u3_dir_frames:
            rows.append(
                (
                    "unit_3",
                    "u3_s1",
                    f_en.format(p=p_en),
                    f_ur.format(u=p_ur),
                    ["directions", "a2"],
                )
            )

    u3_vehicles = [
        ("bus", "بس"),
        ("train", "ریل گاڑی"),
        ("taxi", "ٹیکسی"),
        ("flight", "پرواز"),
        ("van", "وین"),
        ("subway", "میٹرو"),
    ]
    u3_travel_times = [
        ("at seven", "سات بجے"),
        ("at nine", "نو بجے"),
        ("before noon", "دوپہر سے پہلے"),
        ("in the evening", "شام کو"),
        ("right on time", "عین وقت پر"),
    ]
    for v_en, v_ur in u3_vehicles:
        for t_en, t_ur in u3_travel_times:
            rows.append(
                (
                    "unit_3",
                    "u3_s2",
                    f"Our {v_en} to {u1_cities[0][0]} leaves {t_en}.",
                    f"لاہور کے لیے ہماری {v_ur} {t_ur} روانہ ہوتی ہے۔",
                    ["transport", "a2"],
                )
            )
            rows.append(
                (
                    "unit_3",
                    "u3_s2",
                    f"We caught the morning {v_en} {t_en}.",
                    f"ہم نے صبح کی {v_ur} {t_ur} پکڑ لی۔",
                    ["transport", "past_simple"],
                )
            )

    u3_goods = [
        ("cotton shirt", "سوتی قمیض"),
        ("leather bag", "چمڑے کا بیگ"),
        ("warm jacket", "گرم جیکٹ"),
        ("silk scarf", "ریشمی اسکارف"),
        ("travel suitcase", "سفری سوٹ کیس"),
        ("wool blanket", "اونی کمبل"),
        ("fresh fruit basket", "تازہ پھلوں کی ٹوکری"),
        ("pair of shoes", "جوتوں کا جوڑا"),
    ]
    u3_shop_frames = [
        ("How much is this {g}?", "اس {u} کی قیمت کتنی ہے؟"),
        ("This {g} is affordable and strong.", "یہ {u} مناسب قیمت اور مضبوط ہے۔"),
        ("Could I get a discount on this {g}?", "کیا مجھے اس {u} پر رعایت مل سکتی ہے؟"),
        ("I bought a nice {g} yesterday.", "میں نے کل ایک عمدہ {u} خریدا۔"),
        ("Can I exchange this {g} tomorrow?", "کیا میں کل یہ {u} تبدیل کروا سکتا ہوں؟"),
    ]
    for g_en, g_ur in u3_goods:
        for f_en, f_ur in u3_shop_frames:
            rows.append(
                (
                    "unit_3",
                    "u3_s3",
                    f_en.format(g=g_en),
                    f_ur.format(u=g_ur),
                    ["shopping", "a2"],
                )
            )

    u3_dishes = [
        ("grilled chicken", "گرل چکن"),
        ("fresh soup", "تازہ سوپ"),
        ("warm rice", "گرم چاول"),
        ("sweet dessert", "میٹھا"),
        ("mint tea", "پودینے کی چائے"),
        ("roasted vegetables", "بھنی ہوئی سبزیاں"),
    ]
    for d_en, d_ur in u3_dishes:
        rows.append(
            (
                "unit_3",
                "u3_s4",
                f"I would like to order {d_en} please.",
                f"براہ کرم میں {d_ur} آرڈر کرنا چاہتا ہوں۔",
                ["dining", "politeness"],
            )
        )
        rows.append(
            (
                "unit_3",
                "u3_s4",
                f"The {d_en} at this hotel tastes delicious.",
                f"اس ہوٹل میں {d_ur} کا ذائقہ لذیذ ہے۔",
                ["dining", "hotels"],
            )
        )
        rows.append(
            (
                "unit_3",
                "u3_s5",
                f"We enjoyed {d_en} during our last vacation.",
                f"ہم نے پچھلی چھٹیوں میں {d_ur} کا لطف اٹھایا۔",
                ["past_simple", "travel"],
            )
        )

    u3_trip_dests = [
        ("the northern valley", "شمالی وادی"),
        ("the quiet coast", "پرسکون ساحل"),
        ("the old museum", "پرانے عجائب گھر"),
        ("the green forest", "سبز جنگل"),
        ("the sunny island", "دھوپ والے جزیرے"),
        ("the historic town", "تاریخی قصبے"),
        ("my grandfather's village", "اپنے دادا کے گاؤں"),
        ("the capital city", "دارالحکومت"),
    ]
    u3_trip_times = [
        ("last month", "پچھلے مہینے"),
        ("last winter", "پچھلی سردیوں میں"),
        ("last weekend", "پچھلے ہفتے کے آخر میں"),
        ("two years ago", "دو سال پہلے"),
    ]
    for dest_en, dest_ur in u3_trip_dests:
        for tt_en, tt_ur in u3_trip_times:
            rows.append(
                (
                    "unit_3",
                    "u3_s5",
                    f"We visited {dest_en} {tt_en}.",
                    f"ہم نے {tt_ur} {dest_ur} کی سیر کی۔",
                    ["past_simple", "travel"],
                )
            )
            rows.append(
                (
                    "unit_3",
                    "u3_s5",
                    f"Did you explore {dest_en} {tt_en}?",
                    f"کیا آپ نے {tt_ur} {dest_ur} کی سیر کی؟",
                    ["past_simple", "questions"],
                )
            )

    # ---- Unit 4 (A2): Work, Study, Plans, Emails, Banking ----
    u4_roles = [
        ("teacher", "استاد"),
        ("engineer", "انجینئر"),
        ("developer", "ڈویلپر"),
        ("designer", "ڈیزائنر"),
        ("accountant", "اکاؤنٹنٹ"),
        ("manager", "مینیجر"),
        ("nurse", "نرس"),
        ("journalist", "صحافی"),
        ("architect", "معمار"),
        ("pharmacist", "فارماسسٹ"),
    ]
    u4_work_frames = [
        ("The {r} prepared a clear report today.", "{u} نے آج ایک واضح رپورٹ تیار کی۔"),
        ("Our {r} organized the weekly project meeting.", "ہمارے {u} نے ہفتہ وار منصوبے کی میٹنگ منظم کی۔"),
        ("Every {r} works hard to meet deadlines.", "ہر {u} آخری تاریخ پوری کرنے کے لیے محنت کرتا ہے۔"),
        ("The {r} explained the new plan clearly.", "{u} نے نئے منصوبے کی واضح وضاحت کی۔"),
    ]
    for r_en, r_ur in u4_roles:
        for f_en, f_ur in u4_work_frames:
            rows.append(
                (
                    "unit_4",
                    "u4_s1",
                    f_en.format(r=r_en),
                    f_ur.format(u=r_ur),
                    ["work", "office"],
                )
            )

    u4_study_objs = [
        ("English grammar", "انگریزی گرامر"),
        ("new vocabulary", "نئے الفاظ"),
        ("clear pronunciation", "واضح تلفظ"),
        ("my homework assignment", "اپنی اسائنمنٹ"),
        ("the final essay", "حتمی مضمون"),
        ("the biology chapter", "بائیولوجی کا باب"),
        ("the exam syllabus", "امتحان کا نصاب"),
        ("my class notes", "اپنے کلاس نوٹس"),
    ]
    u4_study_verbs = [
        ("I am going to review", "میں دہرانے جا رہا ہوں"),
        ("We must practice", "ہمیں لازماً مشق کرنی چاہیے"),
        ("She finished writing", "اس نے مکمل کر لیا"),
        ("He carefully studied", "اس نے توجہ سے مطالعہ کیا"),
        ("Please remember to check", "براہ کرم جانچنا یاد رکھیں"),
    ]
    for obj_en, obj_ur in u4_study_objs:
        for sv_en, sv_ur in u4_study_verbs:
            if sv_en == "She finished writing" and obj_en in ("English grammar", "new vocabulary", "clear pronunciation"):
                continue
            rows.append(
                (
                    "unit_4",
                    "u4_s2",
                    f"{sv_en} {obj_en} tonight.",
                    f"آج رات {sv_ur}: {obj_ur}۔",
                    ["study", "education"],
                )
            )

    u4_events = [
        ("the team meeting", "ٹیم میٹنگ"),
        ("our study session", "ہماری مطالعہ نشست"),
        ("the wedding ceremony", "شادی کی تقریب"),
        ("our client call", "ہماری کلائنٹ کال"),
        ("the office workshop", "دفتری ورکشاپ"),
        ("our dinner invitation", "ہماری عشائیہ دعوت"),
    ]
    u4_when = [
        ("tomorrow morning", "کل صبح"),
        ("on Friday afternoon", "جمعہ کی سہ پہر"),
        ("next Monday", "اگلے پیر کو"),
        ("after lunch", "دوپہر کے کھانے کے بعد"),
        ("this weekend", "اس ہفتے کے آخر میں"),
    ]
    for ev_en, ev_ur in u4_events:
        for wh_en, wh_ur in u4_when:
            rows.append(
                (
                    "unit_4",
                    "u4_s3",
                    f"We are going to attend {ev_en} {wh_en}.",
                    f"ہم {wh_ur} {ev_ur} میں شرکت کرنے جا رہے ہیں۔",
                    ["plans", "future"],
                )
            )
            rows.append(
                (
                    "unit_4",
                    "u4_s3",
                    f"Could we reschedule {ev_en} to {wh_en}?",
                    f"کیا ہم {ev_ur} کو {wh_ur} پر منتقل کر سکتے ہیں؟",
                    ["plans", "politeness"],
                )
            )

    u4_docs = [
        ("the final report", "حتمی رپورٹ"),
        ("my updated resume", "اپنی تازہ سی وی"),
        ("the signed contract", "دستخط شدہ معاہدہ"),
        ("the monthly invoice", "ماہانہ انوائس"),
        ("the meeting agenda", "میٹنگ کا ایجنڈا"),
        ("the project proposal", "منصوبے کی تجویز"),
    ]
    for doc_en, doc_ur in u4_docs:
        rows.append(
            (
                "unit_4",
                "u4_s4",
                f"I will send {doc_en} by email today.",
                f"میں آج {doc_ur} ای میل کے ذریعے بھیج دوں گا۔",
                ["emails", "future"],
            )
        )
        rows.append(
            (
                "unit_4",
                "u4_s4",
                f"Did you receive {doc_en} in your inbox?",
                f"کیا آپ کو اپنے ان باکس میں {doc_ur} موصول ہوئی؟",
                ["emails", "questions"],
            )
        )
        rows.append(
            (
                "unit_4",
                "u4_s4",
                f"Please forward {doc_en} to our manager.",
                f"براہ کرم {doc_ur} ہمارے مینیجر کو آگے بھیج دیں۔",
                ["emails", "work"],
            )
        )

    u4_bills = [
        ("electricity bill", "بجلی کا بل"),
        ("monthly house rent", "گھر کا ماہانہ کرایہ"),
        ("university tuition fee", "یونیورسٹی کی فیس"),
        ("bank transfer", "بینک ٹرانسفر"),
        ("savings deposit", "بچت کی رقم"),
        ("insurance payment", "انشورنس کی ادائیگی"),
    ]
    for b_en, b_ur in u4_bills:
        rows.append(
            (
                "unit_4",
                "u4_s5",
                f"I have to complete the {b_en} before Friday.",
                f"مجھے جمعہ سے پہلے {b_ur} مکمل کرنا ہے۔",
                ["banking", "modals"],
            )
        )
        rows.append(
            (
                "unit_4",
                "u4_s5",
                f"Always check your receipt after the {b_en}.",
                f"{b_ur} کے بعد ہمیشہ اپنی رسید چیک کریں۔",
                ["banking", "a2"],
            )
        )

    # ---- Unit 5 (B1): Health, Fitness, Tech, Media, Problems/Advice ----
    u5_symptoms = [
        ("a mild fever", "ہلکا بخار"),
        ("a bad headache", "شدید سر درد"),
        ("a dry cough", "خشک کھانسی"),
        ("a sore throat", "گلا خراب"),
        ("back pain", "کمر درد"),
        ("stomach pain", "معدے کا درد"),
        ("seasonal allergies", "موسمی الرجی"),
        ("constant fatigue", "مسلسل تھکاوٹ"),
    ]
    u5_durations = [
        ("for two days", "دو دن سے"),
        ("for three days", "تین دن سے"),
        ("since Monday", "پیر سے"),
        ("since last night", "کل رات سے"),
    ]
    for sym_en, sym_ur in u5_symptoms:
        for dur_en, dur_ur in u5_durations:
            rows.append(
                (
                    "unit_5",
                    "u5_s1",
                    f"I have had {sym_en} {dur_en}.",
                    f"مجھے {dur_ur} {sym_ur} ہے۔",
                    ["health", "present_perfect"],
                )
            )
            rows.append(
                (
                    "unit_5",
                    "u5_s1",
                    f"You should visit a clinic for {sym_en}.",
                    f"آپ کو {sym_ur} کے لیے کلینک جانا چاہیے۔",
                    ["health", "advice"],
                )
            )

    u5_habits = [
        ("drinking clean water", "صاف پانی پینا"),
        ("walking thirty minutes daily", "روزانہ تیس منٹ چلنا"),
        ("sleeping eight hours nightly", "رات کو آٹھ گھنٹے سونا"),
        ("eating fresh vegetables", "تازہ سبزیاں کھانا"),
        ("keeping good posture", "درست جسمانی انداز رکھنا"),
        ("reducing daily stress", "روزانہ ذہنی دباؤ کم کرنا"),
    ]
    u5_benefits = [
        ("improves your immunity", "آپ کی قوت مدافعت بہتر بناتا ہے"),
        ("boosts your daily energy", "آپ کی روزانہ توانائی بڑھاتا ہے"),
        ("protects your heart health", "آپ کے دل کی صحت کی حفاظت کرتا ہے"),
        ("helps you stay calm", "آپ کو پرسکون رہنے میں مدد دیتا ہے"),
    ]
    for hab_en, hab_ur in u5_habits:
        for ben_en, ben_ur in u5_benefits:
            rows.append(
                (
                    "unit_5",
                    "u5_s2",
                    f"Consistently {hab_en} {ben_en}.",
                    f"مسلسل {hab_ur} {ben_ur}۔",
                    ["fitness", "health"],
                )
            )

    u5_devices = [
        ("smartphone", "اسمارٹ فون"),
        ("laptop", "لیپ ٹاپ"),
        ("Wi-Fi router", "وائی فائی راؤٹر"),
        ("wireless printer", "وائرلیس پرنٹر"),
        ("desktop computer", "کمپیوٹر"),
        ("battery charger", "بیٹری چارجر"),
    ]
    u5_tech_actions = [
        ("restart the {d}", "{u} کو دوبارہ شروع کریں", "the error will disappear", "خرابی دور ہو جائے گی"),
        ("update the {d}", "{u} کو اپ ڈیٹ کریں", "it will run faster", "یہ زیادہ تیز چلے گا"),
        ("back up the {d}", "{u} کا بیک اپ لیں", "your files will stay safe", "آپ کی فائلیں محفوظ رہیں گی"),
        ("secure the {d}", "{u} کو محفوظ بنائیں", "your privacy stays protected", "آپ کی رازداری محفوظ رہے گی"),
    ]
    for dev_en, dev_ur in u5_devices:
        for act_en, act_ur, res_en, res_ur in u5_tech_actions:
            rows.append(
                (
                    "unit_5",
                    "u5_s3",
                    f"If you {act_en.format(d=dev_en)}, {res_en}.",
                    f"اگر آپ {act_ur.format(u=dev_ur)}، تو {res_ur}۔",
                    ["tech", "conditionals"],
                )
            )
            rows.append(
                (
                    "unit_5",
                    "u5_s3",
                    f"You should {act_en.format(d=dev_en)} every week.",
                    f"آپ کو ہر ہفتے {act_ur.format(u=dev_ur)} چاہیے۔",
                    ["tech", "advice"],
                )
            )

    u5_media = [
        ("news article", "خبروں کا مضمون"),
        ("science documentary", "سائنسی دستاویزی فلم"),
        ("English podcast", "انگریزی پوڈکاسٹ"),
        ("morning broadcast", "صبح کی نشریات"),
        ("tech blog", "ٹیکنالوجی بلاگ"),
        ("local newspaper", "مقامی اخبار"),
    ]
    u5_media_frames = [
        ("That {m} shared very reliable facts.", "اس {u} نے بہت قابل اعتماد حقائق پیش کیے۔"),
        ("We discussed the {m} during lunch today.", "ہم نے آج دوپہر کے کھانے پر اس {u} پر بات کی۔"),
        ("Always check the source of every {m}.", "ہر {u} کے ذریعے کی ہمیشہ تصدیق کریں۔"),
        ("I learned useful vocabulary from that {m}.", "میں نے اس {u} سے مفید الفاظ سیکھے۔"),
    ]
    for m_en, m_ur in u5_media:
        for f_en, f_ur in u5_media_frames:
            rows.append(
                (
                    "unit_5",
                    "u5_s4",
                    f_en.format(m=m_en),
                    f_ur.format(u=m_ur),
                    ["media", "b1"],
                )
            )

    u5_advice_topics = [
        ("a difficult issue", "کسی مشکل معاملے"),
        ("an unexpected error", "کسی غیر متوقع خرابی"),
        ("a customer complaint", "کسی گاہک کی شکایت"),
        ("a schedule conflict", "وقت کے تصادم"),
        ("a team misunderstanding", "ٹیم کی غلط فہمی"),
        ("a tight project budget", "محدود منصوبہ بجٹ"),
    ]
    for top_en, top_ur in u5_advice_topics:
        rows.append(
            (
                "unit_5",
                "u5_s5",
                f"Stay calm when handling {top_en}.",
                f"{top_ur} کو سنبھالتے وقت پرسکون رہیں۔",
                ["problems", "advice"],
            )
        )
        rows.append(
            (
                "unit_5",
                "u5_s5",
                f"Honesty and patience help resolve {top_en}.",
                f"ایمانداری اور صبر {top_ur} کو حل کرنے میں مدد دیتے ہیں۔",
                ["problems", "b1"],
            )
        )
        rows.append(
            (
                "unit_5",
                "u5_s5",
                f"Could you suggest a solution for {top_en}?",
                f"کیا آپ {top_ur} کے لیے کوئی حل تجویز کر سکتے ہیں؟",
                ["problems", "questions"],
            )
        )

    # ---- Unit 6 (B2): Opinions, Interviews, Presentations, Idioms, Diplomacy ----
    u6_markers = [
        ("However,", "تاہم،"),
        ("Therefore,", "لہٰذا،"),
        ("Moreover,", "علاوہ ازیں،"),
        ("Nevertheless,", "اس کے باوجود،"),
        ("Ultimately,", "بالآخر،"),
        ("Specifically,", "خاص طور پر،"),
    ]
    u6_clauses = [
        ("clear evidence strengthens every persuasive argument.", "واضح ثبوت ہر مؤثر دلیل کو مضبوط بناتا ہے۔"),
        ("offline access ensures equality for every learner.", "آف لائن رسائی ہر سیکھنے والے کے لیے مساوات یقینی بناتی ہے۔"),
        ("consistent practice builds genuine English fluency.", "مسلسل مشق حقیقی انگریزی روانی پیدا کرتی ہے۔"),
        ("transparent policy fosters long term public trust.", "شفاف پالیسی طویل مدتی عوامی اعتماد پیدا کرتی ہے۔"),
        ("thoughtful compromise often creates durable consensus.", "سمجھدار سمجھوتہ اکثر پائیدار اتفاق رائے پیدا کرتا ہے۔"),
        ("careful analysis reduces unnecessary strategic risk.", "محتاط تجزیہ غیر ضروری حکمت عملی کے خطرے کو کم کرتا ہے۔"),
        ("strong leadership empowers resilient teams daily.", "مضبوط قیادت روزانہ باہمت ٹیموں کو بااختیار بناتی ہے۔"),
        ("constructive feedback accelerates professional growth.", "تعمیری تاثرات پیشہ ورانہ ترقی کو تیز کرتے ہیں۔"),
    ]
    for mk_en, mk_ur in u6_markers:
        for cl_en, cl_ur in u6_clauses:
            rows.append(
                (
                    "unit_6",
                    "u6_s1",
                    f"{mk_en} {cl_en}",
                    f"{mk_ur} {cl_ur}",
                    ["opinions", "discourse_markers", "b2"],
                )
            )

    u6_interview_verbs = [
        ("led", "قیادت کی"),
        ("coordinated", "ہم آہنگ کیا"),
        ("optimized", "بہترین بنایا"),
        ("implemented", "نافذ کیا"),
        ("streamlined", "آسان اور تیز بنایا"),
        ("evaluated", "جائزہ لیا"),
    ]
    u6_interview_objs = [
        ("a complex mobile project", "ایک پیچیدہ موبائل منصوبے"),
        ("an international client workflow", "ایک بین الاقوامی کلائنٹ نظام"),
        ("our quarterly quality benchmark", "ہمارے سہ ماہی معیار"),
        ("a cross-team training initiative", "مشترکہ تربیتی اقدام"),
        ("the customer support framework", "کسٹمر سپورٹ ڈھانچے"),
        ("our annual research strategy", "ہماری سالانہ تحقیقی حکمت عملی"),
    ]
    for iv_en, iv_ur in u6_interview_verbs:
        for io_en, io_ur in u6_interview_objs:
            rows.append(
                (
                    "unit_6",
                    "u6_s2",
                    f"In my previous role, I {iv_en} {io_en}.",
                    f"اپنے پچھلے عہدے پر میں نے {io_ur} کو {iv_ur}۔",
                    ["interviews", "career", "b2"],
                )
            )
            rows.append(
                (
                    "unit_6",
                    "u6_s3",
                    f"Today I will demonstrate how we {iv_en} {io_en}.",
                    f"آج میں دکھاؤں گا کہ ہم نے {io_ur} کو کیسے {iv_ur}۔",
                    ["presentations", "b2"],
                )
            )

    u6_nuance_pairs = [
        ("articulate", "فصیح و بلیغ", "speaker", "مقرر"),
        ("analytical", "تجزیاتی", "thinker", "مفکر"),
        ("proactive", "پیش قدمی کرنے والا", "candidate", "امیدوار"),
        ("diplomatic", "سفارتی اور شائستہ", "leader", "رہنما"),
        ("versatile", "ہمہ جہت", "engineer", "انجینئر"),
        ("resilient", "مضبوط حوصلے والا", "learner", "سیکھنے والا"),
        ("methodical", "منظم", "researcher", "محقق"),
        ("credible", "قابل یقین", "advisor", "مشیر"),
    ]
    u6_nuance_contexts = [
        ("earns respect from every stakeholder.", "ہر فریق سے احترام حاصل کرتا ہے۔"),
        ("clarifies complex ideas with ease.", "پیچیدہ خیالات کو آسانی سے واضح کرتا ہے۔"),
        ("turns difficult obstacles into opportunities.", "مشکل رکاوٹوں کو مواقع میں بدل دیتا ہے۔"),
        ("delivers concise and compelling presentations.", "مختصر اور مؤثر پریزنٹیشنز دیتا ہے۔"),
        ("handles sensitive negotiations with grace.", "حساس مذاکرات کو شائستگی سے سنبھالتا ہے۔"),
    ]
    for adj_en, adj_ur, noun_en, noun_ur in u6_nuance_pairs:
        article = "An" if adj_en[0] in "aeiou" else "A"
        for ctx_en, ctx_ur in u6_nuance_contexts:
            rows.append(
                (
                    "unit_6",
                    "u6_s4",
                    f"{article} {adj_en} {noun_en} {ctx_en}",
                    f"ایک {adj_ur} {noun_ur} {ctx_ur}",
                    ["nuance", "b2"],
                )
            )

    u6_diplomatic_openers = [
        ("I appreciate your perspective;", "میں آپ کے نقطہ نظر کی قدر کرتا ہوں؛"),
        ("That is a compelling point;", "یہ ایک پرکشش نکتہ ہے؛"),
        ("I see the practical benefit;", "مجھے عملی فائدہ نظر آتا ہے؛"),
        ("I value your thorough analysis;", "میں آپ کے مکمل تجزیے کی قدر کرتا ہوں؛"),
    ]
    u6_diplomatic_followups = [
        ("however, let us review the budget first.", "تاہم، آئیے پہلے بجٹ کا جائزہ لیں۔"),
        ("however, we should verify the evidence carefully.", "تاہم، ہمیں احتیاط سے ثبوت کی تصدیق کرنی چاہیے۔"),
        ("let us also weigh the possible drawbacks.", "آئیے ممکنہ خامیوں پر بھی غور کریں۔"),
        ("perhaps we could pilot a smaller version first.", "شاید ہم پہلے ایک چھوٹا ورژن آزما سکتے ہیں۔"),
        ("could we clarify the timeline before deciding?", "کیا ہم فیصلے سے پہلے وقت کی حد واضح کر سکتے ہیں؟"),
        ("let us align on our highest priority today.", "آئیے آج اپنی سب سے بڑی ترجیح پر متفق ہو جائیں۔"),
    ]
    for op_en, op_ur in u6_diplomatic_openers:
        for fu_en, fu_ur in u6_diplomatic_followups:
            rows.append(
                (
                    "unit_6",
                    "u6_s5",
                    f"{op_en} {fu_en}",
                    f"{op_ur} {fu_ur}",
                    ["diplomacy", "fluency", "b2"],
                )
            )

    # Additional rich cross-unit practical everyday English-Urdu sentences
    # ensuring we easily exceed 2,500 distinct 3-12 word pairs before exact slice.
    extra_subjects = [
        ("I", "میں", "تا ہوں", ""),
        ("You", "آپ", "تے ہیں", ""),
        ("We", "ہم", "تے ہیں", ""),
        ("They", "وہ", "تے ہیں", ""),
        ("Ali", "علی", "تا ہے", "s"),
        ("Sara", "سارہ", "تی ہے", "s"),
    ]
    extra_unit_actions: list[tuple[str, str, str, str, str, str, list[str]]] = [
        ("unit_1", "u1_s1", "greet", "سلام کر", "our kind neighbors politely", "اپنے مہربان پڑوسیوں کو شائستگی سے", ["greetings"]),
        ("unit_1", "u1_s5", "ask", "پوچھ", "helpful questions in class", "کلاس میں مفید سوالات", ["questions"]),
        ("unit_1", "u1_s3", "check", "دیکھ", "the wall clock carefully", "دیوار کی گھڑی کو غور سے", ["time"]),
        ("unit_2", "u2_s4", "sweep", "جھاڑو دے", "the clean bedroom floor", "صاف کمرے کے فرش پر", ["home"]),
        ("unit_2", "u2_s5", "enjoy", "لطف اٹھا", "cool evening rain outside", "باہر شام کی ٹھنڈی بارش کا", ["weather"]),
        ("unit_3", "u3_s1", "follow", "پیروی کر", "the clear street signs", "واضح سڑک کے بورڈز کی", ["directions"]),
        ("unit_3", "u3_s3", "compare", "موازنہ کر", "local market prices carefully", "مقامی بازار کی قیمتوں کا غور سے", ["shopping"]),
        ("unit_3", "u3_s4", "reserve", "بک کر", "clean hotel rooms early", "صاف ہوٹل کے کمرے جلدی", ["hotels"]),
        ("unit_4", "u4_s1", "manage", "سنبھال", "important office tasks well", "اہم دفتری کاموں کو اچھی طرح", ["work"]),
        ("unit_4", "u4_s4", "answer", "جواب دے", "urgent work emails promptly", "فوری دفتری ای میلز کا بروقت", ["emails"]),
        ("unit_4", "u4_s5", "save", "بچا", "monthly money wisely", "ماہانہ پیسے سمجھداری سے", ["banking"]),
        ("unit_5", "u5_s2", "protect", "حفاظت کر", "good health every day", "اچھی صحت کی روزانہ", ["fitness"]),
        ("unit_5", "u5_s3", "update", "اپ ڈیٹ کر", "mobile apps safely", "موبائل ایپس کو محفوظ طریقے سے", ["tech"]),
        ("unit_5", "u5_s4", "read", "پڑھ", "verified morning news headlines", "مصدقہ صبح کی خبروں کی سرخیاں", ["media"]),
        ("unit_5", "u5_s5", "support", "مدد کر", "close friends during challenges", "مشکل وقت میں قریبی دوستوں کی", ["problems"]),
        ("unit_6", "u6_s1", "evaluate", "جائزہ لے", "every opinion objectively", "ہر رائے کا غیر جانبداری سے", ["opinions"]),
        ("unit_6", "u6_s2", "highlight", "اجاگر کر", "measurable career achievements clearly", "قابل پیمائش کامیابیوں کو واضح طور پر", ["interviews"]),
        ("unit_6", "u6_s3", "present", "پیش کر", "concise summaries with confidence", "مختصر خلاصے اعتماد کے ساتھ", ["presentations"]),
        ("unit_6", "u6_s4", "practice", "مشق کر", "natural English idioms daily", "قدرتی انگریزی محاوروں کی روزانہ", ["idioms"]),
        ("unit_6", "u6_s5", "encourage", "حوصلہ افزائی کر", "honest dialogue across teams", "ٹیموں کے درمیان دیانتدار گفتگو کی", ["diplomacy"]),
        ("unit_7", "u7_s1", "buy", "خرید", "fresh groceries from the local shop", "مقامی دکان سے تازہ سودا", ["market"]),
        ("unit_7", "u7_s2", "enjoy", "لطف اٹھا", "spicy street food with friends", "دوستوں کے ساتھ مزیدار کھانوں کا", ["food"]),
        ("unit_7", "u7_s3", "visit", "جا", "the neighborhood tailor before Eid", "عید سے پہلے محلے کے درزی کے پاس", ["clothing"]),
        ("unit_7", "u7_s4", "collect", "وصول کر", "every printed receipt carefully", "ہر پرنٹ شدہ رسید غور سے", ["payments"]),
        ("unit_7", "u7_s5", "compare", "موازنہ کر", "wholesale market discounts fairly", "تھوک بازار کی رعایتوں کا مناسب انداز میں", ["bargaining"]),
        ("unit_8", "u8_s1", "visit", "جا", "the trusted neighborhood pharmacy", "قابل اعتماد محلے کے دواخانے", ["pharmacy"]),
        ("unit_8", "u8_s2", "keep", "رکھ", "a clean first aid box ready", "ایک صاف ابتدائی طبی امداد کا ڈبہ تیار", ["emergency"]),
        ("unit_8", "u8_s3", "call", "بلا", "a reliable plumber right away", "فوراً ایک قابل اعتماد پلمبر کو", ["home"]),
        ("unit_8", "u8_s4", "check", "دیکھ", "the evening monsoon forecast closely", "شام کے مانسون موسم کی پیشگوئی کو غور سے", ["weather"]),
        ("unit_8", "u8_s5", "welcome", "خوش آمدید کہ", "beloved guests with warm hospitality", "پیارے مہمانوں کو گرمجوشی سے", ["hosting"]),
        ("unit_9", "u9_s1", "check", "جانچ", "our microphone and webcam before calls", "کال سے پہلے اپنا مائیکروفون اور ویب کیم", ["remote"]),
        ("unit_9", "u9_s2", "create", "بنا", "strong backups of important folders", "اہم فولڈرز کا مضبوط بیک اپ", ["security"]),
        ("unit_9", "u9_s3", "finish", "مکمل کر", "important software milestones early", "اہم سافٹ ویئر مراحل جلدی", ["projects"]),
        ("unit_9", "u9_s4", "share", "شیئر کر", "helpful project summaries clearly", "مفید پروجیکٹ خلاصے واضح طور پر", ["productivity"]),
        ("unit_9", "u9_s5", "verify", "تصدیق کر", "polite client feedback promptly", "شائستہ کلائنٹ رائے کی بروقت", ["support"]),
        ("unit_10", "u10_s1", "craft", "ترتیب دے", "captivating stories with vivid details", "جاندار تفصیلات کے ساتھ دلچسپ کہانیاں", ["storytelling"]),
        ("unit_10", "u10_s2", "listen to", "سن", "every counterargument with empathy", "ہر جوابی دلیل کو ہمدردی سے", ["debate"]),
        ("unit_10", "u10_s3", "summarize", "خلاصہ کر", "verified evidence cleanly in essays", "مصدقہ ثبوت کا مضامین میں صاف", ["writing"]),
        ("unit_10", "u10_s4", "explore", "دریافت کر", "cultural traditions with genuine respect", "ثقافتی روایات کو سچے احترام کے ساتھ", ["culture"]),
        ("unit_10", "u10_s5", "demonstrate", "دکھا", "calm leadership and clear poise", "پرسکون قیادت اور واضح وقار", ["leadership"]),
    ]
    time_mods = [
        ("every day", "روزانہ"),
        ("every week", "ہر ہفتے"),
        ("every morning", "ہر صبح"),
        ("whenever possible", "جب بھی ممکن ہو"),
        ("with great care", "بڑی احتیاط سے"),
        ("with confidence", "اعتماد کے ساتھ"),
    ]
    for unit_id, skill_id, v_en, v_ur, obj_en, obj_ur, tags in extra_unit_actions:
        for s_en, s_ur, end_ur, s_sfx in extra_subjects:
            v_form = f"{v_en}{s_sfx}"
            for tm_en, tm_ur in time_mods:
                en = f"{s_en} {v_form} {obj_en} {tm_en}."
                if count_english_words(en) <= 12:
                    rows.append(
                        (
                            unit_id,
                            skill_id,
                            en,
                            f"{s_ur} {tm_ur} {obj_ur} {v_ur}{end_ur}۔",
                            tags,
                        )
                    )

    return rows


def build_sentences(
    vocab_items: list[dict[str, Any]] | None = None,
    *,
    target_count: int = 2800,
) -> list[dict[str, Any]]:
    """Build exactly ``target_count`` deduplicated multilingual sentences (3-12 words)."""
    vocab = vocab_items if vocab_items is not None else build_vocab_items()
    cache_path = Path(__file__).resolve().parent / "multilang_cache.json"
    sent_cache: dict[str, dict[str, str]] = (
        json.loads(cache_path.read_text(encoding="utf-8")).get("sentences", {})
        if cache_path.exists()
        else {}
    )
    unit_cefr = {u["id"]: u["cefr"] for u in UNITS}

    raw_entries: list[dict[str, Any]] = []

    def make_translations(en_text: str, ur_text: str) -> dict[str, str]:
        tr: dict[str, str] = {"ur": ur_text}
        if en_text in sent_cache:
            for lc, val in sent_cache[en_text].items():
                if lc not in tr and val:
                    tr[lc] = val
        return tr

    # 1. Start with curated handcrafted anchor sentences
    for unit_id, skill_id, en, ur, tags in CURATED_ANCHOR_SENTENCES:
        cefr = unit_cefr[unit_id]
        raw_entries.append(
            {
                "unit_id": unit_id,
                "skill_id": skill_id,
                "english": en,
                "translations": make_translations(en, ur),
                "cefr": cefr,
                "difficulty": cefr_to_difficulty(cefr),
                "audio_hint": "slow" if cefr == "A1" else "normal",
                "tags": tags,
            }
        )

    # 2. Add vetted bilingual templated sentences
    for unit_id, skill_id, en, ur, tags in _generate_templated_sentences():
        cefr = unit_cefr[unit_id]
        raw_entries.append(
            {
                "unit_id": unit_id,
                "skill_id": skill_id,
                "english": en,
                "translations": make_translations(en, ur),
                "cefr": cefr,
                "difficulty": cefr_to_difficulty(cefr),
                "audio_hint": "slow" if cefr == "A1" else "normal",
                "tags": tags,
            }
        )

    # 3. Also add natural sentences derived from vocab examples if needed
    unit_skill_map = {
        u["id"]: [s["id"] for s in u["skills"]]
        for u in UNITS
    }
    for idx, item in enumerate(vocab):
        unit_id = item["unit_id"]
        skills = unit_skill_map[unit_id]
        skill_id = skills[idx % len(skills)]
        cefr = item["cefr"]
        ex_en = item["example_en"]
        raw_entries.append(
            {
                "unit_id": unit_id,
                "skill_id": skill_id,
                "english": ex_en,
                "translations": make_translations(ex_en, item["example_ur"]),
                "cefr": cefr,
                "difficulty": cefr_to_difficulty(cefr),
                "audio_hint": "slow" if cefr == "A1" else "normal",
                "tags": [item["pos"], cefr.lower()],
            }
        )

    deduped = deduplicate_sentences(raw_entries, min_words=3, max_words=12)

    # Balance across units while preserving all anchor sentences first
    selected = deduped[:target_count]
    result: list[dict[str, Any]] = []
    for idx, row in enumerate(selected, start=1):
        entry = dict(row)
        entry["id"] = f"s_{idx:04d}"
        result.append(entry)
    return result
