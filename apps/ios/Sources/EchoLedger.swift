import SwiftUI

struct EchoLedger:View {
    struct Line:Identifiable,Codable {
        var id=UUID()
        let payer:String
        let payee:String?
        let cents:Int
        let title:String
        let shares:[String]
    }
    struct Book:Codable { var members=[String]();var lines=[Line]() }
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var book=Book()
    @State private var person=""
    @State private var payer=""
    @State private var payee=""
    @State private var amount=""
    @State private var title=""
    @State private var split=Set<String>()
    @State private var repayment=false
    @State private var error=""
    @State private var remove=false
    private var key:String {"echo.ledger."+event.id.uuidString}
    private var cents:Int? {
        let v=amount.clean.replacingOccurrences(of:",",with:".")
        guard v.range(of:"^[0-9]{1,7}(\\.[0-9]{1,2})?$",options:.regularExpression) != nil,
              let n=Decimal(string:v,locale:Locale(identifier:"en_US_POSIX")),n>0 else{return nil}
        return NSDecimalNumber(decimal:n*100).intValue
    }
    private func euro(_ v:Int)->String {(Double(v)/100).formatted(.currency(code:"EUR"))}
    private var net:[String:Int] {
        var balances=[String:Int]()
        for line in book.lines {
            balances[line.payer,default:0]+=line.cents
            if let to=line.payee {balances[to,default:0]-=line.cents}
            else {
                let n=line.shares.count
                for (i,p) in line.shares.enumerated() {
                    balances[p,default:0]-=line.cents/n+(i<line.cents%n ? 1:0)
                }
            }
        }
        return balances
    }
    private func save(_ value:Book){
        do {
            if !desk.demo {
                if value.members.isEmpty {Vault.erase(key)}
                else {try Vault.store(String(decoding:JSONEncoder().encode(value),as:UTF8.self),key)}
            }
            book=value;error=""
        } catch {self.error="Impossible de conserver le calcul sur cet appareil."}
    }
    var body:some View {
        Form {
            participants
            if book.members.count>1 {transaction}
            journal
        }.navigationTitle("Partage des dépenses")
        .confirmationDialog("Effacer les calculs de cet événement sur cet appareil ?",isPresented:$remove,titleVisibility:.visible){
            Button("Effacer",role:.destructive){save(Book());split=[];payer="";payee=""}
        }
        .task {
            guard !desk.demo,let data=Vault.read(key) else{return}
            do {book=try JSONDecoder().decode(Book.self,from:Data(data.utf8));split=Set(book.members)}
            catch {self.error="Journal illisible."}
        }
    }
    private var participants:some View {
            Section("Participants") {
                Text("Calcul local indépendant du budget partagé. Utilisez des alias. Aucun paiement ne sera envoyé.").font(.caption)
                HStack {
                    TextField("Alias",text:$person)
                    Button("Ajouter"){
                        var next=book;next.members.append(person.clean)
                        save(next);if error.isEmpty {split.insert(person.clean);person=""}
                    }.disabled(person.clean.isEmpty || book.members.contains(person.clean) || person.count>32)
                }
                if !error.isEmpty {Text(error).foregroundStyle(.orange)}
                let balances=net
                ForEach(book.members,id:\.self){name in
                    let n=balances[name] ?? 0
                    LabeledContent(name,value:(n<0 ? "Doit " : n>0 ? "Reçoit " : "")+euro(abs(n)))
                }
            }
    }
    private var transaction:some View {
                Section {
                    Picker("Opération",selection:$repayment){
                        Text("Dépense").tag(false);Text("Remboursement").tag(true)
                    }.pickerStyle(.segmented)
                    participant("Payé par",selection:$payer)
                    if repayment {participant("Versé à",selection:$payee)}
                    else {
                        TextField("Libellé",text:$title)
                        ForEach(book.members,id:\.self){m in
                            Toggle(m,isOn:Binding(get:{split.contains(m)},set:{v in if v {split.insert(m)} else {split.remove(m)}}))
                        }
                    }
                    TextField("Montant en euros",text:$amount).keyboardType(.decimalPad)
                    Button("Enregistrer"){
                        guard let cents else{return}
                        var next=book
                        next.lines.append(Line(payer:payer,payee:repayment ? payee:nil,cents:cents,title:repayment ? "Remboursement":title,shares:book.members.filter{split.contains($0)}))
                        save(next);if error.isEmpty {amount="";title=""}
                    }.disabled(cents==nil || payer.isEmpty || (repayment ? payee.isEmpty || payer==payee : split.isEmpty || title.clean.isEmpty))
                }
    }
    private var journal:some View {
            Section("Journal") {
                ForEach(Array(book.lines.reversed())) {line in
                    VStack(alignment:.leading){
                        LabeledContent(line.title,value:euro(line.cents))
                        Text(line.payer+" → "+(line.payee ?? line.shares.joined(separator:", "))).font(.caption)
                    }.swipeActions { Button("Retirer",role:.destructive){
                        var next=book;next.lines.removeAll{$0.id==line.id};save(next)
                    }}
                }
                Button("Effacer les comptes locaux",role:.destructive){remove=true}
            }
    }
    private func participant(_ name:String,selection:Binding<String>)->some View {
        Picker(name,selection:selection){ Text("Choisir").tag("");ForEach(book.members,id:\.self){Text($0)} }
    }
}
