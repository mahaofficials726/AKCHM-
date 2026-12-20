// Run spec files in name order (admin.e2e before reports.e2e): the admin suite
// asserts Family IDs that depend on being the first data in the fresh database.
const Sequencer = require('@jest/test-sequencer').default;

class ByName extends Sequencer {
  sort(tests) {
    return [...tests].sort((a, b) => a.path.localeCompare(b.path));
  }
}

module.exports = ByName;
