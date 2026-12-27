using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

namespace DXFnest
{
    public class ControlloPezzi : Form
    {
        private readonly DataGridView griglia = new DataGridView();
        private readonly Label totale = new Label();

        public ControlloPezzi()
        {
            Text = "Controllo pezzi";
            Size = new Size(560, 450);

            griglia.Dock = DockStyle.Fill;
            griglia.ReadOnly = true;
            griglia.AllowUserToAddRows = false;
            griglia.RowHeadersVisible = false;
            griglia.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill;
            griglia.Columns.Add("nome", "Pezzo");
            griglia.Columns.Add("richiesti", "Richiesti");
            griglia.Columns.Add("inseriti", "Inseriti");
            griglia.Columns.Add("mancanti", "Mancanti");
            griglia.Columns[0].FillWeight = 250;

            totale.Dock = DockStyle.Bottom;
            totale.Height = 30;
            totale.TextAlign = ContentAlignment.MiddleCenter;

            Controls.Add(griglia);
            Controls.Add(totale);
        }

        public void Aggiorna(IEnumerable<PartItem> pezzi)
        {
            griglia.Rows.Clear();
            int mancanti = 0;

            // prima i pezzi con più copie mancanti
            foreach (PartItem p in pezzi.OrderByDescending(x => x.IniQty - x.UsedQty))
            {
                int manca = p.IniQty - p.UsedQty;
                int riga = griglia.Rows.Add(p.Name, p.IniQty, p.UsedQty, manca);
                griglia.Rows[riga].DefaultCellStyle.BackColor =
                    manca > 0 ? Color.MistyRose : Color.Honeydew;
                mancanti += manca;
            }

            totale.Text = mancanti == 0 ? "Tutti i pezzi inseriti" : $"Pezzi mancanti: {mancanti}";
            totale.ForeColor = mancanti == 0 ? Color.DarkGreen : Color.DarkRed;
        }
    }
}