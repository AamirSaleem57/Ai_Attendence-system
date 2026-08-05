import pymysql

conn = pymysql.connect(host='localhost', user='root', password='', database='ai_attendance_db')
cursor = conn.cursor()

alter_queries = [
    "ALTER TABLE users ADD COLUMN token VARCHAR(500) DEFAULT NULL AFTER password_hash",
    "ALTER TABLE attendance_corrections ADD COLUMN course_id INT DEFAULT NULL AFTER attendance_detail_id",
    "ALTER TABLE attendance_corrections ADD COLUMN date DATE DEFAULT NULL AFTER course_id",
    "ALTER TABLE attendance_corrections ADD COLUMN attendance_id INT DEFAULT NULL AFTER date",
]

for q in alter_queries:
    try:
        cursor.execute(q)
        print(f'OK: {q[:60]}...')
    except Exception as e:
        if 'Duplicate column' in str(e):
            print(f'Already exists: {q[:60]}...')
        else:
            print(f'ERROR: {e}')

conn.commit()

cursor.execute('DESCRIBE users')
print('\n=== users columns ===')
for row in cursor.fetchall():
    print(f'  {row[0]}')

cursor.execute('DESCRIBE attendance_corrections')
print('\n=== attendance_corrections columns ===')
for row in cursor.fetchall():
    print(f'  {row[0]}')

conn.close()
