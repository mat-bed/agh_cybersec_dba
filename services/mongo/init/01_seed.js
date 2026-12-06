// 01_seed.js — inicjalizacja bazy secacademy_nosql w MongoDB 8
db = db.getSiblingDB('secacademy_nosql');

db.users.insertMany([
    {
        username: 'admin',
        password: 'SuperMongoAdminPassword999!',
        role: 'administrator',
        email: 'admin@secacademy.local',
        mfa_enabled: false
    },
    {
        username: 'j.nowak',
        password: 'LabPass123!',
        role: 'analyst',
        email: 'j.nowak@secacademy.local',
        mfa_enabled: true
    },
    {
        username: 'a.zielinska',
        password: 'LabPass123!',
        role: 'developer',
        email: 'a.zielinska@secacademy.local',
        mfa_enabled: false
    },
    {
        username: 'm.kowalski',
        password: 'LabPass123!',
        role: 'ciso',
        email: 'm.kowalski@secacademy.local',
        mfa_enabled: true
    }
]);

db.device_events.insertMany([
    {
        device_id: 'fw-edge-01',
        event_type: 'connection_blocked',
        source_ip: '198.51.100.42',
        severity: 'high',
        timestamp: new Date('2025-05-01T03:14:10Z'),
        details: { port: 5432, proto: 'TCP', reason: 'rate_limit_exceeded' }
    },
    {
        device_id: 'db-pg-01',
        event_type: 'large_export',
        username: 'svc_reporting',
        severity: 'critical',
        timestamp: new Date('2025-05-02T01:15:00Z'),
        details: { table: 'sensitive_data.employee_compensation', rows: 6100 }
    },
    {
        device_id: 'workstation-14',
        event_type: 'login_success',
        username: 'a.zielinska',
        severity: 'info',
        timestamp: new Date('2025-05-02T09:02:11Z'),
        details: { os: 'Linux', auth: 'ldap' }
    }
]);
