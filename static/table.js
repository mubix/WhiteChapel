// Sort existing cells without parsing their contents as HTML.
const table = document.querySelector('table[data-sortable]');
const headers = table.tHead.rows[0].cells;
const body = table.tBodies[0];

function sortBy(column) {
  const direction = headers[column].ariaSort === 'ascending' ? -1 : 1;
  for (const header of headers) header.removeAttribute('aria-sort');
  headers[column].ariaSort = direction === 1 ? 'ascending' : 'descending';

  const rows = Array.from(body.rows);
  rows.sort((a, b) => direction * a.cells[column].textContent.localeCompare(b.cells[column].textContent));
  for (const row of rows) body.append(row);
}

Array.from(headers).forEach((header, index) => {
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = header.textContent;
  button.addEventListener('click', () => sortBy(index));
  header.replaceChildren(button);
});

sortBy(1);
sortBy(0);
