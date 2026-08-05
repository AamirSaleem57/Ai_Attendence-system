"""Seed all remaining tables with realistic random data so reports/dashboards have content."""
import sys, random
sys.path.insert(0, '.')
from datetime import datetime, date, time, timedelta
from app.core.database import SessionLocal
from app.models.db_models import (
    User, Teacher, Student, Subject, SubjectAllocation, StudentEnrollment,
    Timetable, Lecture, AttendanceSession, AttendanceDetail, Semester, Section,
    AcademicYear, Department, Program, Classroom, LeaveRequest, AttendanceCorrection,
    Assignment, AssignmentSubmission, ExamSchedule, Holiday, Notification,
    NotificationReceiver, AttendanceRule
)
from sqlalchemy import text, func

db = SessionLocal()
random.seed(42)

today = date.today()
days_map = {0: 'Monday', 1: 'Tuesday', 2: 'Wednesday', 3: 'Thursday',
            4: 'Friday', 5: 'Saturday', 6: 'Sunday'}
status_weights = ['present', 'present', 'present', 'present', 'absent', 'present', 'late', 'present', 'present', 'present']
leave_types = ['casual', 'medical', 'emergency', 'duty', 'personal']
correction_statuses = ['pending', 'approved', 'rejected', 'forwarded_to_admin']
exam_types = ['mid', 'final', 'quiz', 'practical']
notification_types = ['attendance_alert', 'low_attendance', 'assignment', 'quiz', 'exam', 'holiday', 'timetable_change', 'leave_approval', 'correction_decision', 'announcement']
target_types = ['semester', 'section', 'specific_user']
holiday_names = [
    ('Eid-ul-Fitr', 'public'), ('Eid-ul-Adha', 'public'), ('Independence Day', 'public'),
    ('Labour Day', 'public'), ('Iqbal Day', 'public'), ('Quaid-e-Azam Day', 'public'),
    ('Winter Break', 'university'), ('Spring Break', 'university'),
    ('Sports Gala', 'department'), ('Annual Tech Conference', 'department')
]

teacher_names = ['Dr. Ahmed Khan', 'Prof. Sara Ali', 'Mr. Usman Riaz', 'Ms. Fatima Zahra', 'Dr. Bilal Hassan']

try:
    # 1. SEED ATTENDANCE RULES (for each allocation)
    existing_rules = db.query(AttendanceRule).count()
    if existing_rules == 0:
        print('--- Attendance Rules ---')
        for alloc in db.query(SubjectAllocation).all():
            rule = AttendanceRule(
                subject_allocation_id=alloc.id,
                start_time_offset=random.randint(5, 15),
                late_time_limit=random.randint(10, 20),
                closing_time_offset=random.randint(5, 15),
                grace_period=random.randint(3, 10)
            )
            db.add(rule)
        db.flush()
        print(f'  Created attendance rules for all allocations')

    # 2. SEED ADDITIONAL ATTENDANCE SESSIONS & DETAILS
    existing_session_count = db.query(AttendanceSession).count()
    target_sessions = 150  # Add more sessions for variety
    sessions_to_add = max(0, target_sessions - existing_session_count)

    if sessions_to_add > 0:
        print(f'\n--- Additional Attendance ({sessions_to_add} more sessions) ---')
        allocations = db.query(SubjectAllocation).all()
        classroom = db.query(Classroom).first()
        admin_user = db.query(User).filter(User.role == 'super_admin').first()

        added = 0
        for d in range(30, 0, -1):  # Past 30 days
            if added >= sessions_to_add:
                break
            att_date = today - timedelta(days=d)
            if att_date.weekday() >= 5:
                continue

            for alloc in allocations:
                if added >= sessions_to_add:
                    break
                # Check if session already exists for this date + allocation
                existing = db.query(Lecture).join(
                    Timetable, Lecture.timetable_id == Timetable.id
                ).filter(
                    Timetable.subject_allocation_id == alloc.id,
                    Lecture.lecture_date == att_date
                ).first()
                if existing:
                    continue

                slot = Timetable(
                    subject_allocation_id=alloc.id,
                    classroom_id=classroom.id if classroom else 1,
                    day_of_week=days_map[att_date.weekday()],
                    start_time=time(8, 0), end_time=time(9, 30)
                )
                db.add(slot)
                db.flush()

                lecture = Lecture(
                    timetable_id=slot.id, lecture_number=1,
                    lecture_topic=f'Lecture {d}',
                    lecture_date=att_date, lecture_duration=90,
                    status='completed'
                )
                db.add(lecture)
                db.flush()

                session = AttendanceSession(
                    lecture_id=lecture.id,
                    start_time=datetime.combine(att_date, time(8, 0)),
                    end_time=datetime.combine(att_date, time(9, 30)),
                    status='closed'
                )
                db.add(session)
                db.flush()

                # Get students for this allocation
                alloc_subject = db.query(Subject).filter(Subject.id == alloc.subject_id).first()
                enrolled_students = db.query(StudentEnrollment).filter(
                    StudentEnrollment.subject_id == alloc.subject_id
                ).all()
                student_ids = [e.student_id for e in enrolled_students]

                for sid in student_ids:
                    att_status = random.choice(status_weights + ['excused', 'holiday', 'leave_approved'])
                    detail = AttendanceDetail(
                        attendance_session_id=session.id,
                        student_id=sid,
                        course_id=alloc.subject_id,
                        date=att_date,
                        time_in=time(8, random.randint(0, 30)),
                        status=att_status,
                        marked_by=admin_user.id if admin_user else 6,
                        method=random.choice(['manual', 'face', 'offline']),
                    )
                    db.add(detail)
                added += 1

        db.flush()
        print(f'  Added {added} additional attendance sessions')
    else:
        print(f'\n--- Attendance: {existing_session_count} sessions already exist ---')

    # 3. SEED ATTENDANCE CORRECTIONS
    existing_corrections = db.query(AttendanceCorrection).count()
    if existing_corrections == 0:
        print('\n--- Attendance Corrections ---')
        details = db.query(AttendanceDetail).filter(
            AttendanceDetail.status.in_(['absent', 'late'])
        ).all()
        selected = random.sample(details, min(15, len(details)))
        for det in selected:
            student = db.query(Student).filter(Student.id == det.student_id).first()
            if not student:
                continue
            correction = AttendanceCorrection(
                attendance_detail_id=det.id,
                course_id=det.course_id,
                date=det.date,
                student_id=det.student_id,
                requested_status=random.choice(['present', 'late', 'excused']),
                reason=random.choice([
                    'I was present but not marked', 'Had an emergency',
                    'Technical issue with face recognition', 'Late due to traffic',
                    'Was in the classroom but system missed me',
                    'Attended the lecture but forgot to check in'
                ]),
                status=random.choice(['pending', 'approved', 'rejected']),
                remarks='Auto-seeded for demo' if random.random() > 0.5 else None
            )
            db.add(correction)
        db.flush()
        print(f'  Created 15 attendance corrections (various statuses)')

    # 4. SEED LEAVE REQUESTS
    existing_leaves = db.query(LeaveRequest).count()
    if existing_leaves == 0:
        print('\n--- Leave Requests ---')
        # Get student users
        student_users = db.query(User).filter(User.role == 'student').all()
        teacher_users = db.query(User).filter(User.role == 'teacher').all()
        for i in range(20):
            user = random.choice(student_users)
            start = today - timedelta(days=random.randint(1, 60))
            end = start + timedelta(days=random.randint(0, 3))
            status = random.choice(['pending', 'approved', 'rejected', 'approved', 'pending'])
            leave = LeaveRequest(
                user_id=user.id,
                leave_type=random.choice(leave_types),
                start_date=start,
                end_date=end,
                reason=random.choice([
                    'Medical appointment', 'Family emergency', 'Personal work',
                    'Not feeling well', 'Attending a wedding', 'Going out of station',
                    'Doctor appointment', 'Fever and cold'
                ]),
                status=status,
                approved_by=random.choice(teacher_users).id if status in ['approved', 'rejected'] else None,
                remarks='Approved' if status == 'approved' else ('Rejected - insufficient docs' if status == 'rejected' else None)
            )
            db.add(leave)
        db.flush()
        print(f'  Created 20 leave requests (various statuses)')

    # 5. SEED ASSIGNMENTS + SUBMISSIONS
    existing_assignments = db.query(Assignment).count()
    if existing_assignments == 0:
        print('\n--- Assignments ---')
        allocations = db.query(SubjectAllocation).all()
        assignment_titles = [
            'Assignment 1: Fundamentals', 'Assignment 2: Advanced Topics',
            'Mid-term Project', 'Lab Report', 'Research Paper Summary',
            'Case Study Analysis', 'Problem Set', 'Quiz Preparation'
        ]
        for i in range(15):
            alloc = random.choice(allocations)
            due = today + timedelta(days=random.randint(-10, 20))
            status = 'closed' if due < today else 'active'
            assignment = Assignment(
                subject_allocation_id=alloc.id,
                title=random.choice(assignment_titles),
                description=f'Complete the assignment for {alloc.subject_id}. Submit before due date.',
                due_date=datetime.combine(due, time(23, 59)),
                status=status
            )
            db.add(assignment)
            db.flush()

            # Submissions for closed assignments
            if status == 'closed':
                students = db.query(StudentEnrollment).filter(
                    StudentEnrollment.subject_id == alloc.subject_id
                ).all()
                for se in students[:random.randint(1, 3)]:
                    sub = AssignmentSubmission(
                        assignment_id=assignment.id,
                        student_id=se.student_id,
                        file_path='/uploads/assignments/demo_submission.pdf',
                        submitted_at=datetime.combine(
                            due - timedelta(days=random.randint(1, 5)),
                            time(random.randint(8, 20), random.randint(0, 59))
                        ),
                        remarks=random.choice(['Good work', 'Needs improvement', None, None])
                    )
                    db.add(sub)
        db.flush()
        print(f'  Created 15 assignments with submissions')

    # 6. SEED EXAM SCHEDULES
    existing_exams = db.query(ExamSchedule).count()
    if existing_exams == 0:
        print('\n--- Exam Schedules ---')
        allocations = db.query(SubjectAllocation).all()
        classrooms = db.query(Classroom).all()
        if not classrooms:
            classrooms = [db.query(Classroom).first()]
        for i in range(12):
            alloc = random.choice(allocations)
            exam_date = today + timedelta(days=random.randint(-60, 30))
            exam = ExamSchedule(
                subject_allocation_id=alloc.id,
                exam_type=random.choice(exam_types),
                exam_date=exam_date,
                start_time=time(9, 0) if random.random() > 0.5 else time(14, 0),
                end_time=time(12, 0) if random.random() > 0.5 else time(17, 0),
                classroom_id=random.choice(classrooms).id if classrooms else 1,
                status='completed' if exam_date < today else ('scheduled' if exam_date >= today else 'postponed')
            )
            db.add(exam)
        db.flush()
        print(f'  Created 12 exam schedules')

    # 7. SEED HOLIDAYS
    existing_holidays = db.query(Holiday).count()
    if existing_holidays == 0:
        print('\n--- Holidays ---')
        for name, htype in holiday_names:
            if htype == 'public':
                hstart = date(today.year, random.choice([3, 6, 8, 12]), random.choice([14, 23, 25]))
                hend = hstart + timedelta(days=random.randint(1, 3))
            elif htype == 'university':
                hstart = date(today.year, random.choice([1, 6, 12]), random.choice([20, 25]))
                hend = hstart + timedelta(days=random.randint(5, 14))
            else:
                hstart = date(today.year, random.choice([3, 4, 10, 11]), random.choice([10, 15, 20]))
                hend = hstart + timedelta(days=1)
            holiday = Holiday(
                name=name, holiday_type=htype,
                start_date=hstart, end_date=hend
            )
            db.add(holiday)
        db.flush()
        print(f'  Created 10 holidays')

    # 8. SEED NOTIFICATIONS + RECEIVERS
    existing_notifs = db.query(Notification).count()
    if existing_notifs == 0:
        print('\n--- Notifications ---')
        teacher_users = db.query(User).filter(User.role == 'teacher').all()
        student_users = db.query(User).filter(User.role == 'student').all()
        all_student_ids = [u.id for u in student_users]

        notification_messages = {
            'attendance_alert': ['Your attendance is being monitored', 'Please ensure regular attendance'],
            'low_attendance': ['Your attendance has dropped below 75%', 'Low attendance warning - please improve'],
            'assignment': ['New assignment posted', 'Assignment deadline approaching'],
            'exam': ['Exam schedule published', 'Mid-term exams starting soon'],
            'holiday': ['Upcoming holiday announced', 'University will remain closed'],
            'announcement': ['Important announcement from department', 'General notice for all students'],
            'timetable_change': ['Timetable has been updated', 'Class schedule changed for next week'],
            'leave_approval': ['Your leave request has been processed', 'Leave status updated'],
            'correction_decision': ['Attendance correction request reviewed', 'Your correction request status'],
        }

        for notif_type, messages in notification_messages.items():
            sender = random.choice(teacher_users)
            msg = random.choice(messages)
            target_type = random.choice(target_types)
            target_id = None

            notif = Notification(
                sender_id=sender.id,
                title=notif_type.replace('_', ' ').title(),
                message=msg,
                priority=random.choice(['low', 'medium', 'high', 'medium']),
                notification_type=notif_type,
                target_type=target_type,
                target_id=target_id
            )
            db.add(notif)
            db.flush()

            # Send to random subset of students
            receivers = random.sample(all_student_ids, min(random.randint(2, 6), len(all_student_ids)))
            for rid in receivers:
                nr = NotificationReceiver(
                    notification_id=notif.id,
                    receiver_id=rid,
                    is_read=1 if random.random() > 0.6 else 0
                )
                db.add(nr)

        db.flush()
        print(f'  Created notifications with receivers')

    # 9. SEED TIMETABLE UPDATES (add lab sessions, multiple slots per allocation)
    existing_timetable_count = db.query(Timetable).count()
    if existing_timetable_count < 20:
        print('\n--- Additional Timetable (Lab/Practical slots) ---')
        allocations = db.query(SubjectAllocation).all()
        for alloc in allocations:
            for day in range(5):  # Mon-Fri
                existing_slot = db.query(Timetable).filter(
                    Timetable.subject_allocation_id == alloc.id,
                    Timetable.day_of_week == days_map[day]
                ).first()
                if existing_slot:
                    continue
                slot = Timetable(
                    subject_allocation_id=alloc.id,
                    classroom_id=random.choice(range(1, 3)),
                    day_of_week=days_map[day],
                    start_time=time(10, 0) if day % 2 == 0 else time(14, 0),
                    end_time=time(11, 30) if day % 2 == 0 else time(15, 30),
                    lecture_type=random.choice(['lab', 'theory', 'hybrid']),
                    status='active'
                )
                db.add(slot)
        db.flush()
        print(f'  Added lab/timetable slots')

    db.commit()
    print(f'\n{"="*50}')
    print('ALL DATA SEEDING COMPLETE!')
    print(f'{"="*50}')

    # Summary
    counts = {
        'AttendanceRules': db.query(AttendanceRule).count(),
        'AttendanceSessions': db.query(AttendanceSession).count(),
        'AttendanceDetails': db.query(AttendanceDetail).count(),
        'AttendanceCorrections': db.query(AttendanceCorrection).count(),
        'LeaveRequests': db.query(LeaveRequest).count(),
        'Assignments': db.query(Assignment).count(),
        'AssignmentSubmissions': db.query(AssignmentSubmission).count(),
        'ExamSchedules': db.query(ExamSchedule).count(),
        'Holidays': db.query(Holiday).count(),
        'Notifications': db.query(Notification).count(),
        'NotificationReceivers': db.query(NotificationReceiver).count(),
        'Timetable': db.query(Timetable).count(),
    }
    for k, v in counts.items():
        print(f'  {k}: {v}')

except Exception as e:
    db.rollback()
    print(f'ERROR: {e}')
    import traceback; traceback.print_exc()
finally:
    db.close()
