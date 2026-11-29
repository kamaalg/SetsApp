const pool = require('../config/database');
const bcrypt = require('bcryptjs');
const { v4: uuidv4 } = require('uuid');
require('dotenv').config();

const ensureOrganization = async ({ name, description, notificationEmail }) => {
  const existing = await pool.query(
    'SELECT id FROM organizations WHERE name = $1 LIMIT 1',
    [name]
  );

  if (existing.rows.length > 0) {
    return existing.rows[0].id;
  }

  const created = await pool.query(
    `INSERT INTO organizations (name, description, notification_email)
     VALUES ($1, $2, $3)
     RETURNING id`,
    [name, description, notificationEmail]
  );

  return created.rows[0].id;
};

const upsertUser = async ({ email, password, firstName, lastName, role, organizationId }) => {
  const hashed = await bcrypt.hash(password, 10);

  await pool.query(
    `INSERT INTO users (email, password, first_name, last_name, role, organization_id)
     VALUES ($1, $2, $3, $4, $5, $6)
     ON CONFLICT (email)
     DO UPDATE SET
       password = EXCLUDED.password,
       first_name = EXCLUDED.first_name,
       last_name = EXCLUDED.last_name,
       role = EXCLUDED.role,
       organization_id = EXCLUDED.organization_id`,
    [email, hashed, firstName, lastName, role, organizationId]
  );
};

const upsertInspectionConfig = async ({ organizationId, locations, inspectionTypes, additionalFields }) => {
  await pool.query(
    `INSERT INTO organization_inspection_configs
     (organization_id, locations, inspection_types, additional_fields, updated_at)
     VALUES ($1, $2::jsonb, $3::jsonb, $4::jsonb, NOW())
     ON CONFLICT (organization_id)
     DO UPDATE SET
       locations = EXCLUDED.locations,
       inspection_types = EXCLUDED.inspection_types,
       additional_fields = EXCLUDED.additional_fields,
       updated_at = NOW()`,
    [
      organizationId,
      JSON.stringify(locations),
      JSON.stringify(inspectionTypes),
      JSON.stringify(additionalFields),
    ]
  );
};

const createChecklistWithSections = async ({ organizationId, title, description, checklistType, sections }) => {
  const existing = await pool.query(
    `SELECT id
     FROM checklists
     WHERE organization_id = $1 AND title = $2 AND checklist_type = $3
     LIMIT 1`,
    [organizationId, title, checklistType]
  );

  let checklistId = existing.rows[0]?.id;

  if (!checklistId) {
    checklistId = uuidv4();
    await pool.query(
      `INSERT INTO checklists (id, title, description, checklist_type, organization_id)
       VALUES ($1, $2, $3, $4, $5)`,
      [checklistId, title, description, checklistType, organizationId]
    );
  } else {
    await pool.query(
      `DELETE FROM audit_responses
       WHERE checklist_item_id IN (
         SELECT id FROM checklist_items WHERE checklist_id = $1
       )`,
      [checklistId]
    );
    await pool.query('DELETE FROM checklist_sections WHERE checklist_id = $1', [checklistId]);
    await pool.query('DELETE FROM checklist_items WHERE checklist_id = $1', [checklistId]);
  }

  for (let sectionIndex = 0; sectionIndex < sections.length; sectionIndex++) {
    const section = sections[sectionIndex];
    const sectionResult = await pool.query(
      `INSERT INTO checklist_sections (checklist_id, title, order_index)
       VALUES ($1, $2, $3)
       RETURNING id`,
      [checklistId, section.title, sectionIndex]
    );

    const sectionId = sectionResult.rows[0].id;

    for (let itemIndex = 0; itemIndex < section.items.length; itemIndex++) {
      await pool.query(
        `INSERT INTO checklist_items (checklist_id, section_id, item_text, order_index)
         VALUES ($1, $2, $3, $4)`,
        [checklistId, sectionId, section.items[itemIndex], itemIndex]
      );
    }
  }
};

const seedDatabase = async () => {
  try {
    const afbOrgId = await ensureOrganization({
      name: 'AFB Manufacturing',
      description: 'AFB plant operations',
      notificationEmail: 'afb-admin@test.com',
    });

    const giltexOrgId = await ensureOrganization({
      name: 'Giltex Logistics',
      description: 'Giltex warehouse and logistics operations',
      notificationEmail: 'giltex-admin@test.com',
    });

    await upsertInspectionConfig({
      organizationId: afbOrgId,
      locations: [
        'Baş Ofis',
        'Mərkəz Filial',
        'Nərimanov Filial',
        'Sahil Filial',
        'Neftçilər Filial',
        'Sumqayıt Filial',
        'Gəncə Filial',
        'Qəbələ Filial',
        'Həyat Filial',
        '1 Saylı şöbə',
        '2 Saylı şöbə',
        '3 Saylı şöbə',
        '4 Saylı şöbə',
      ],
      inspectionTypes: ['SƏTƏM sahə yoxlama'],
      additionalFields: [],
    });

    await upsertInspectionConfig({
      organizationId: giltexOrgId,
      locations: ['Giltex North Warehouse', 'Giltex Loading Bay', 'Giltex Dispatch Center'],
      inspectionTypes: ['Routine', 'Fire Safety', 'Equipment Integrity'],
      additionalFields: [],
    });

    await upsertUser({
      email: 'admin@test.com',
      password: 'admin123',
      firstName: 'Admin',
      lastName: 'User',
      role: 'admin',
      organizationId: afbOrgId,
    });

    await upsertUser({
      email: 'admin_afb@test.com',
      password: 'adminafb123',
      firstName: 'AFB',
      lastName: 'Admin',
      role: 'org_admin',
      organizationId: afbOrgId,
    });

    await upsertUser({
      email: 'admin_giltex@test.com',
      password: 'admingiltex123',
      firstName: 'Giltex',
      lastName: 'Admin',
      role: 'org_admin',
      organizationId: giltexOrgId,
    });

    await upsertUser({
      email: 'auditor@test.com',
      password: 'auditor123',
      firstName: 'John',
      lastName: 'Auditor',
      role: 'auditor',
      organizationId: afbOrgId,
    });

    await upsertUser({
      email: 'afb@test.com',
      password: 'afb123',
      firstName: 'AFB',
      lastName: 'Auditor',
      role: 'auditor',
      organizationId: afbOrgId,
    });

    await upsertUser({
      email: 'giltex@test.com',
      password: 'giltex123',
      firstName: 'Giltex',
      lastName: 'Auditor',
      role: 'auditor',
      organizationId: giltexOrgId,
    });

    await createChecklistWithSections({
      organizationId: afbOrgId,
      title: 'Checklist SƏTƏM sahə yoxlama',
      description: 'AFB üçün sahə yoxlama checklisti',
      checklistType: 'SƏTƏM sahə yoxlama',
      sections: [
        {
          title: '2.1 Yanğınsöndürmə vasitələri',
          items: [
            'Yanğınsöndürən balonların sayı kifayətdirmi?',
            'Balonlar əlçatan və görünən yerdədirmi?',
            'Son texniki baxış tarixi keçməyib?',
            'Balonların təzyiq göstəricisi normaldır?',
            'Balonların növü uyğun seçilib? (CO₂, toz və s.)',
          ],
        },
        {
          title: '2.2 Yanğın aşkarlama və siqnalizasiya',
          items: [
            'Yanğın siqnalizasiya sistemi aktiv işləyirmi?',
            'Tüstü detektorları quraşdırılıb?',
            'Sistem mütəmadi test olunurmu?',
          ],
        },
        {
          title: '2.3 Evakuasiya',
          items: [
            'Evakuasiya planları mövcuddur və görünəndir?',
            'Təcili çıxış qapıları bağlı deyil və maneəsizdir?',
            'İşçilər evakuasiya prosedurunu bilir?',
          ],
        },
        {
          title: '3. Elektrik təhlükəsizliyi',
          items: [
            'Açıq naqillər və riskli qoşulmalar varmı?',
            'Elektrik panelləri kilidlidir?',
            'Panellər üzərində xəbərdarlıq nişanları var?',
            'Rozetkalar və uzadıcılar normaya uyğundur?',
            'Çoxsaylı cihazlar bir rozetkaya qoşulmayıb?',
            'UPS / generator otağı təhlükəsizdirmi?',
            'Kabel idarəetməsi düzgündür? (yerə səpələnməyib)',
          ],
        },
        {
          title: '4.1 İş yerləri',
          items: [
            'Kreslolar ortopedik və tənzimlənəndir?',
            'Monitor göz səviyyəsindədir?',
            'Klaviatura və siçan rahat yerləşdirilib?',
          ],
        },
        {
          title: '4.2 Fiziki mühit',
          items: [
            'İşıqlandırma kifayət qədərdir?',
            'Təbii işıqdan istifadə olunur?',
            'Temperatur və rütubət normaldır?',
            'Səs-küy səviyyəsi aşağıdır?',
          ],
        },
        {
          title: '4.3 İşçi rifahı',
          items: [
            'İşçilər fasilə rejiminə əməl edir?',
            'Stress və iş yükü idarə olunur?',
          ],
        },
        {
          title: '5. Fövqəladə hallara hazırlıq',
          items: [
            'Fövqəladə hallar planı mövcuddur?',
            'İşçilər təlim keçib? (yanğın, zəlzələ və s.)',
            'İlk tibbi yardım çantası tamdır?',
            'Təcili nömrələr asılıb?',
            'Toplanma nöqtəsi müəyyən olunub?',
          ],
        },
        {
          title: '6. Gigiyena və sanitariya',
          items: [
            'İş yerləri təmizdir?',
            'Sanitar qovşaqlar gigiyenik vəziyyətdədir?',
            'Əl dezinfeksiya vasitələri var?',
            'Kondisioner və ventilyasiya sistemləri işləyir?',
            'Filtrlər mütəmadi dəyişdirilir?',
          ],
        },
      ],
    });

    await createChecklistWithSections({
      organizationId: giltexOrgId,
      title: 'Giltex Routine Operations Checklist',
      description: 'Routine warehouse operations checks',
      checklistType: 'Routine',
      sections: [
        {
          title: 'Warehouse Readiness',
          items: ['Aisles clear', 'Racks stable', 'Lighting adequate'],
        },
      ],
    });

    await createChecklistWithSections({
      organizationId: giltexOrgId,
      title: 'Giltex Fire Safety Checklist',
      description: 'Fire safety checks for warehouse zones',
      checklistType: 'Fire Safety',
      sections: [
        {
          title: 'Fire Prevention',
          items: ['Extinguishers serviced', 'Alarm points accessible', 'Exit routes unobstructed'],
        },
      ],
    });

    await createChecklistWithSections({
      organizationId: giltexOrgId,
      title: 'Giltex Equipment Integrity Checklist',
      description: 'Material handling equipment checks',
      checklistType: 'Equipment Integrity',
      sections: [
        {
          title: 'Equipment Condition',
          items: ['Forklift pre-use check completed', 'Battery charging area safe', 'Hydraulic leaks checked'],
        },
      ],
    });

    console.log('✅ Organizations, users, configs, and type-based checklists prepared');

    console.log('\n🎉 Database seeding complete!');
    console.log('\n📱 Use these credentials to test the app:');
    console.log('\n--- ADMIN LOGIN ---');
    console.log('Email: admin@test.com');
    console.log('Password: admin123');
    console.log('\n--- AUDITOR LOGIN ---');
    console.log('Email: auditor@test.com');
    console.log('Password: auditor123');
    console.log('\n--- AFB TEST USER ---');
    console.log('Email: afb@test.com');
    console.log('Password: afb123');
    console.log('\n--- GILTEX TEST USER ---');
    console.log('Email: giltex@test.com');
    console.log('Password: giltex123');

    process.exit(0);
  } catch (error) {
    console.error('❌ Seeding error:', error);
    process.exit(1);
  }
};

seedDatabase();
