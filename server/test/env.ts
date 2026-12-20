// Runs before each test file: point everything at the test database.
import 'dotenv/config';
process.env.NODE_ENV = 'test';
process.env.DATABASE_URL = process.env.TEST_DATABASE_URL;
process.env.STORAGE_DIR = './storage-test';
process.env.LOGIN_RATE_LIMIT = '1000';
