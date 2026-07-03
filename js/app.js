// Entry point: navigation map + page registry + boot.
import { boot } from './ui.js';
import { pages as overview } from './pages/overview.js';
import { pages as profile } from './pages/profile.js';
import { pages as chapterA } from './pages/chapterA.js';
import { pages as chapterB } from './pages/chapterB.js';
import { pages as chapterC } from './pages/chapterC.js';
import { pages as chapterD } from './pages/chapterD.js';

const NAV = [
  { id: 'A', label: 'Education Outcomes & Earnings', color: '#0070CC', pages: [
    { id: 'A1', title: 'Educational Attainment' },
    { id: 'A2', title: 'Transition to Work (NEET)' },
    { id: 'A3', title: 'Labour Market Outcomes' },
    { id: 'A4', title: 'Earnings Advantage' },
    { id: 'A5', title: 'Outcomes by Field of Study' },
    { id: 'A6', title: 'Equity in Outcomes' },
  ]},
  { id: 'B', label: 'Access, Participation & Progression', color: '#00877A', pages: [
    { id: 'B1', title: 'Enrolment Across the Life Course' },
    { id: 'B2', title: 'Upper Secondary & VET' },
    { id: 'B3', title: 'Tertiary Entry & Profile' },
    { id: 'B4', title: 'What Students Study' },
    { id: 'B5', title: 'International Student Mobility' },
  ]},
  { id: 'C', label: 'Financial Resources', color: '#C8A227', pages: [
    { id: 'C1', title: 'Key Finance Indicators' },
    { id: 'C2', title: 'Financing Early Childhood' },
    { id: 'C3', title: 'Financing Primary & Lower Secondary' },
    { id: 'C4', title: 'Financing Upper Secondary & Vocational' },
    { id: 'C5', title: 'Financing Tertiary Education' },
  ]},
  { id: 'D', label: 'Teachers & the Learning Environment', color: '#8C6BB1', pages: [
    { id: 'D1', title: 'Class Size & Student–Teacher Ratios' },
    { id: 'D2', title: 'The Teaching Workforce' },
    { id: 'D3', title: 'Teachers’ Salaries' },
    { id: 'D4', title: 'School Heads' },
    { id: 'D5', title: 'Teaching & Instruction Time' },
    { id: 'D6', title: 'The School Year' },
  ]},
];

const PAGES = { ...overview, ...profile, ...chapterA, ...chapterB, ...chapterC, ...chapterD };

boot(NAV, PAGES);
