# M14 · Yazma yolları ve sınama eşlemesi

Yolların önüne `/api/` gelir. SQL sütunu `yys.usp_` önekli yordamı veya oturum işlemini belirtir. Senaryolar `src/web/e2e` altındaki `.spec.ts` dosyalarıdır. API testleri gerçek SQL Server üzerinde çalışır. Bu dizin kapsamı gösterir. Son koşum sonucu ayrı kaydedilir.

| POST | SQL veya oturum | İstek, arayüz ve kalıcılık kanıtı |
|---|---|---|
| login, logout | Account, Session, oturum çerezi | authority, portal-home, SessionTests.cs |
| account/password | ChangeOwnPassword | own-password, own-password-ui, eşzamanlı değişiklik ve iki oturumun sonlanması |
| accounts/manage | ManageAccount | account-management, account-ui, reassignment, account-bindings.sql |
| students, admissions | Student, AssignAdmission | signup, lifecycle, admission, admission-ui |
| building/admissions | Admit | admission, admission-ui |
| blocks, rooms, beds | Block, Room, Bed | buildings, versions, labels, edit-versions.sql |
| building/beds | LocalBed | local-beds, bed-ui |
| staff, duties, assignments | Staff, Duty, Assign | versions, staff-schedule, staff-schedule-ui, staff-schedule.sql |
| check-in, transfer | CheckIn, TransferBed | context, lifecycle, freshness, procedures.sql |
| moves | Move | moves, move-ui, move-rollback.sql |
| check-out, building/departure | CheckOut, LocalDeparture | CheckOutTests.cs, local-departure, local-departure-ui, procedures.sql |
| gate | Gate | lifecycle, procedures.sql |
| leaves, decide, delete-draft | Leave, Decide, DeleteLeaveDraft | context, lifecycle, decisions, procedures.sql |
| portal/leaves | PortalLeave | portal-leaves, portal-leave-ui |
| charges, reverse | Charge, Reverse | context, decisions, procedures.sql |
| payment-intents, payment-intents/{key}/acknowledge, payment-intents/{key}/cancel, payments | PaymentIntent, Payment | retry, PaymentIntentTests.cs, H03.sql, payment-browser.sql |
| student/payment-intents, student/payment-intents/{key}/acknowledge, student/payment-intents/{key}/cancel, student/payments | PaymentIntent, Payment | student-pay, student-payment-ui, ortak iptal yordamı için PaymentIntentTests.cs |
| notifications/{id}/read, notifications/read-all | ReadNotification | portal-leaves, program-ui, phase2-notices |
| tickets | Ticket | tickets, ticket-ui |
| internet | Internet | internet, internet-ui |
| programs, programs/apply | ProgramSave, ProgramApply | programs, program-ui |

`accounts/search`, `building/residents`, `operations/{list}/search`, `rooms/search` ve `students/search` arama ölçütlerini gövdede taşır. Veri değiştirmezler.

H01 için öğrenci değişiminde alanlar ve gönderilen kimlikler, H02 için güncel ayrılış önizlemesi ve reddedilen işlemin izi, H03 için yanıt kaybı sonrası tek makbuz ve H04 için ikinci oturumdaki değişikliğin yansıması izlenir. `retry` tarayıcıdaki oturum çerezini kaldırır ve gerçek 401 sonrasında aynı hesabın makbuzunu denetler. Bu senaryo doğal süre aşımını beklemez.
